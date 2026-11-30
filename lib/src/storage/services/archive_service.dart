import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../core/errors/storage_exception.dart';
import '../../core/utils/formatters.dart';
import '../domain/file_entry.dart';
import '../domain/storage_provider.dart';
import '../domain/storage_volume.dart';
import '../domain/transfer_models.dart';
import 'file_transfer_service.dart';
import 'storage_repository.dart';

/// ZIP compression and extraction service working uniformly across all `StorageProvider`s.
class ArchiveService {
  final StorageRepository _repository;
  final Future<Directory> Function()? _tempDirOverride;

  ArchiveService(
    this._repository, {
    this._tempDirOverride,
  });

  Future<FileEntry> compressEntries({
    required StorageVolumeInfo sourceVolume,
    required List<FileEntry> entries,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    required String archiveFileName,
    CancellationToken? cancelToken,
    void Function(TransferProgress progress)? onProgress,
  }) async {
    if (entries.isEmpty) {
      throw const StorageException(
        StorageErrorCode.invalidPath,
        'No items selected to compress.',
      );
    }
    if (targetVolume.isReadOnly) {
      throw StorageException(
        StorageErrorCode.readOnlyFilesystem,
        '${targetVolume.label} is read-only.',
      );
    }

    final normalizedName = archiveFileName.toLowerCase().endsWith('.zip')
        ? archiveFileName
        : '$archiveFileName.zip';
    final srcProvider = _repository.providerFor(sourceVolume);
    final dstProvider = _repository.providerFor(targetVolume);

    final workRoot = await (_tempDirOverride?.call() ?? getTemporaryDirectory());
    final stagingDir = await Directory(
      p.join(workRoot.path, 'novafiles_zip_${DateTime.now().microsecondsSinceEpoch}'),
    ).create(recursive: true);
    final stagedZipPath = p.join(stagingDir.path, normalizedName);

    try {
      final encoder = ZipFileEncoder();
      encoder.create(stagedZipPath);

      int processed = 0;
      for (final entry in entries) {
        cancelToken?.throwIfCancelled();
        await _addEntryToZip(
          encoder: encoder,
          provider: srcProvider,
          volume: sourceVolume,
          entry: entry,
          zipPrefix: '',
          stagingDir: stagingDir,
          cancelToken: cancelToken,
        );
        processed++;
        onProgress?.call(
          TransferProgress(
            operationType: TransferOperationType.compress,
            currentItemName: entry.name,
            completedItems: processed,
            totalItems: entries.length,
            bytesTransferred: processed,
            totalBytes: entries.length,
          ),
        );
      }
      await encoder.close();

      final zipFile = File(stagedZipPath);
      final zipBytes = await zipFile.length();
      final freeBytes = targetVolume.freeBytes;
      if (freeBytes != null && zipBytes > freeBytes) {
        throw StorageException(
          StorageErrorCode.insufficientSpace,
          'Insufficient storage space for "$normalizedName".',
        );
      }
      final maxFileSize = targetVolume.capabilities.maxFileSizeBytes;
      if (maxFileSize != null && zipBytes > maxFileSize) {
        throw StorageException(
          StorageErrorCode.fileTooLargeForFilesystem,
          'Archive exceeds ${targetVolume.filesystemFormat} file size limit.',
        );
      }

      var finalName = normalizedName;
      final existing = await dstProvider.stat(
        targetVolume,
        Formatters.joinPath(targetDirectoryPath, finalName),
      );
      if (existing != null) {
        finalName = await FileTransferService.generateUniqueName(
          provider: dstProvider,
          volume: targetVolume,
          parentPath: targetDirectoryPath,
          desiredName: normalizedName,
        );
      }

      final created = await dstProvider.writeStream(
        targetVolume,
        targetDirectoryPath,
        finalName,
        zipFile.openRead(),
        expectedLength: zipBytes,
        overwrite: false,
        cancelToken: cancelToken,
      );

      final verified = await dstProvider.stat(targetVolume, created.path);
      if (verified == null || verified.sizeBytes != zipBytes) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Compressed archive verification failed.',
        );
      }

      onProgress?.call(
        TransferProgress(
          operationType: TransferOperationType.compress,
          currentItemName: finalName,
          completedItems: entries.length,
          totalItems: entries.length,
          bytesTransferred: zipBytes,
          totalBytes: zipBytes,
          isCompleted: true,
        ),
      );
      return verified;
    } finally {
      if (await stagingDir.exists()) {
        try {
          await stagingDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<TransferResult> extractZip({
    required StorageVolumeInfo sourceVolume,
    required FileEntry zipEntry,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    required ConflictResolver resolveConflict,
    CancellationToken? cancelToken,
    void Function(TransferProgress progress)? onProgress,
  }) async {
    if (targetVolume.isReadOnly) {
      throw StorageException(
        StorageErrorCode.readOnlyFilesystem,
        '${targetVolume.label} is read-only.',
      );
    }

    final srcProvider = _repository.providerFor(sourceVolume);
    final dstProvider = _repository.providerFor(targetVolume);
    final workRoot = await (_tempDirOverride?.call() ?? getTemporaryDirectory());
    final stagingDir = await Directory(
      p.join(workRoot.path, 'novafiles_unzip_${DateTime.now().microsecondsSinceEpoch}'),
    ).create(recursive: true);
    final stagedZipPath = p.join(stagingDir.path, 'archive.zip');

    try {
      final sink = File(stagedZipPath).openWrite();
      try {
        await for (final chunk in srcProvider.openReadStream(
          sourceVolume,
          zipEntry.path,
          cancelToken: cancelToken,
        )) {
          cancelToken?.throwIfCancelled();
          sink.add(chunk);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      final input = InputFileStream(stagedZipPath);
      final archive = ZipDecoder().decodeStream(input);
      try {
        // Pre-compute uncompressed total size and reject any zip-slip traversal entries.
        int totalUncompressed = 0;
        for (final file in archive.files) {
          _sanitizeArchiveEntryParts(file.name);
          if (file.isFile) {
            totalUncompressed += file.size;
          }
        }

        final freeBytes = targetVolume.freeBytes;
        if (freeBytes != null && totalUncompressed > freeBytes) {
          throw StorageException(
            StorageErrorCode.insufficientSpace,
            'Not enough free space to extract archive (${Formatters.formatBytes(totalUncompressed)} required).',
          );
        }

        final verifiedPaths = <String>[];
        int skipped = 0;
        int completed = 0;
        int bytesExtracted = 0;
        ConflictResolution? sticky;

        for (final item in archive.files) {
          cancelToken?.throwIfCancelled();
          final parts = _sanitizeArchiveEntryParts(item.name);
          if (parts.isEmpty) {
            completed++;
            continue;
          }

          // Ensure intermediate directories exist.
          String currentParent = targetDirectoryPath;
          final dirParts = item.isFile ? parts.sublist(0, parts.length - 1) : parts;
          for (final dirName in dirParts) {
            final nextPath = Formatters.joinPath(currentParent, dirName);
            final existing = await dstProvider.stat(targetVolume, nextPath);
            if (existing == null) {
              await dstProvider.createDirectory(targetVolume, currentParent, dirName);
            }
            currentParent = nextPath;
          }

          if (!item.isFile) {
            completed++;
            continue;
          }

          var fileName = parts.last;
          var overwrite = false;
          final destPath = Formatters.joinPath(currentParent, fileName);
          final existing = await dstProvider.stat(targetVolume, destPath);
          if (existing != null) {
            final decision = sticky ??
                await resolveConflict(
                  ConflictPromptRequest(
                    fileName: fileName,
                    existingTarget: existing,
                    incomingBytes: item.size,
                  ),
                );
            if (decision.applyToAll) sticky = decision;
            switch (decision.action) {
              case ConflictAction.replace:
                overwrite = true;
              case ConflictAction.skip:
                skipped++;
                completed++;
                continue;
              case ConflictAction.rename:
                fileName = await FileTransferService.generateUniqueName(
                  provider: dstProvider,
                  volume: targetVolume,
                  parentPath: currentParent,
                  desiredName: fileName,
                );
              case ConflictAction.cancel:
                throw const StorageException(
                  StorageErrorCode.cancelled,
                  'Extraction cancelled.',
                );
            }
          }

          final content = item.content;
          final written = await dstProvider.writeStream(
            targetVolume,
            currentParent,
            fileName,
            Stream<List<int>>.value(content),
            expectedLength: content.length,
            overwrite: overwrite,
            cancelToken: cancelToken,
          );
          verifiedPaths.add(written.path);
          bytesExtracted += content.length;
          completed++;

          onProgress?.call(
            TransferProgress(
              operationType: TransferOperationType.extract,
              currentItemName: fileName,
              completedItems: completed,
              totalItems: archive.files.length,
              bytesTransferred: bytesExtracted,
              totalBytes: totalUncompressed,
            ),
          );
        }

        onProgress?.call(
          TransferProgress(
            operationType: TransferOperationType.extract,
            currentItemName: '',
            completedItems: archive.files.length,
            totalItems: archive.files.length,
            bytesTransferred: bytesExtracted,
            totalBytes: totalUncompressed,
            isCompleted: true,
          ),
        );

        return TransferResult(
          succeededCount: verifiedPaths.length,
          skippedCount: skipped,
          verifiedDestinationPaths: verifiedPaths,
        );
      } finally {
        await archive.clear();
        await input.close();
      }
    } finally {
      if (await stagingDir.exists()) {
        try {
          await stagingDir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<void> _addEntryToZip({
    required ZipFileEncoder encoder,
    required StorageProvider provider,
    required StorageVolumeInfo volume,
    required FileEntry entry,
    required String zipPrefix,
    required Directory stagingDir,
    CancellationToken? cancelToken,
  }) async {
    cancelToken?.throwIfCancelled();
    final zipEntryName =
        zipPrefix.isEmpty ? entry.name : '$zipPrefix/${entry.name}';

    if (!entry.isDirectory) {
      final localCopy = File(
        p.join(
          stagingDir.path,
          'item_${DateTime.now().microsecondsSinceEpoch}_${entry.name}',
        ),
      );
      final sink = localCopy.openWrite();
      try {
        await for (final chunk in provider.openReadStream(
          volume,
          entry.path,
          cancelToken: cancelToken,
        )) {
          cancelToken?.throwIfCancelled();
          sink.add(chunk);
        }
        await sink.flush();
      } finally {
        await sink.close();
      }
      await encoder.addFile(localCopy, zipEntryName);
      if (await localCopy.exists()) {
        await localCopy.delete();
      }
      return;
    }

    final children = await provider.listDirectory(
      volume,
      entry.path,
      includeHidden: true,
    );
    if (children.isEmpty) {
      encoder.addArchiveFile(ArchiveFile.directory(zipEntryName));
      return;
    }
    for (final child in children) {
      await _addEntryToZip(
        encoder: encoder,
        provider: provider,
        volume: volume,
        entry: child,
        zipPrefix: zipEntryName,
        stagingDir: stagingDir,
        cancelToken: cancelToken,
      );
    }
  }

  List<String> _sanitizeArchiveEntryParts(String rawName) {
    final normalized = rawName.replaceAll('\\', '/');
    if (normalized.startsWith('/')) {
      throw StorageException(
        StorageErrorCode.invalidPath,
        'Blocked unsafe absolute archive entry: $rawName',
      );
    }
    final parts = normalized.split('/').where((s) => s.isNotEmpty).toList();
    for (final part in parts) {
      if (part == '..' || part == '.') {
        throw StorageException(
          StorageErrorCode.invalidPath,
          'Blocked unsafe archive path traversal entry: $rawName',
        );
      }
    }
    return parts;
  }
}
