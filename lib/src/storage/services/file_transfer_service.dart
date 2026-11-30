import '../../core/errors/storage_exception.dart';
import '../../core/utils/formatters.dart';
import '../domain/file_entry.dart';
import '../domain/storage_provider.dart';
import '../domain/storage_volume.dart';
import '../domain/transfer_models.dart';
import 'storage_repository.dart';

/// Safe, verifiable multi-file copy and move engine across heterogeneous storage providers.
class FileTransferService {
  final StorageRepository _repository;

  FileTransferService(this._repository);

  Future<TransferResult> copyEntries({
    required StorageVolumeInfo sourceVolume,
    required List<FileEntry> entries,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    required ConflictResolver resolveConflict,
    CancellationToken? cancelToken,
    void Function(TransferProgress progress)? onProgress,
  }) {
    return _executeTransfer(
      operationType: TransferOperationType.copy,
      sourceVolume: sourceVolume,
      entries: entries,
      targetVolume: targetVolume,
      targetDirectoryPath: targetDirectoryPath,
      resolveConflict: resolveConflict,
      cancelToken: cancelToken,
      onProgress: onProgress,
    );
  }

  Future<TransferResult> moveEntries({
    required StorageVolumeInfo sourceVolume,
    required List<FileEntry> entries,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    required ConflictResolver resolveConflict,
    CancellationToken? cancelToken,
    void Function(TransferProgress progress)? onProgress,
  }) {
    return _executeTransfer(
      operationType: TransferOperationType.move,
      sourceVolume: sourceVolume,
      entries: entries,
      targetVolume: targetVolume,
      targetDirectoryPath: targetDirectoryPath,
      resolveConflict: resolveConflict,
      cancelToken: cancelToken,
      onProgress: onProgress,
    );
  }

  Future<TransferResult> _executeTransfer({
    required TransferOperationType operationType,
    required StorageVolumeInfo sourceVolume,
    required List<FileEntry> entries,
    required StorageVolumeInfo targetVolume,
    required String targetDirectoryPath,
    required ConflictResolver resolveConflict,
    CancellationToken? cancelToken,
    void Function(TransferProgress progress)? onProgress,
  }) async {
    if (entries.isEmpty) {
      return const TransferResult(
        succeededCount: 0,
        skippedCount: 0,
        verifiedDestinationPaths: [],
      );
    }

    if (targetVolume.isReadOnly) {
      throw StorageException(
        StorageErrorCode.readOnlyFilesystem,
        '${targetVolume.label} (${targetVolume.filesystemFormat}) is read-only.',
      );
    }
    if (operationType == TransferOperationType.move && sourceVolume.isReadOnly) {
      throw StorageException(
        StorageErrorCode.readOnlyFilesystem,
        '${sourceVolume.label} is read-only; cannot move items off it (use Copy instead).',
      );
    }

    final srcProvider = _repository.providerFor(sourceVolume);
    final dstProvider = _repository.providerFor(targetVolume);

    final planItems = <_PlannedItem>[];
    for (final entry in entries) {
      cancelToken?.throwIfCancelled();
      _guardSelfContainment(sourceVolume, entry, targetVolume, targetDirectoryPath);
      await _collectPlan(
        srcProvider: srcProvider,
        srcVolume: sourceVolume,
        entry: entry,
        targetParent: targetDirectoryPath,
        out: planItems,
        cancelToken: cancelToken,
      );
    }

    final fileItems = planItems.where((i) => !i.isDirectory).toList();
    final totalBytes = fileItems.fold<int>(0, (sum, i) => sum + i.sizeBytes);

    final maxFileSize = targetVolume.capabilities.maxFileSizeBytes;
    if (maxFileSize != null) {
      for (final file in fileItems) {
        if (file.sizeBytes > maxFileSize) {
          throw StorageException(
            StorageErrorCode.fileTooLargeForFilesystem,
            '"${file.entry.name}" (${Formatters.formatBytes(file.sizeBytes)}) exceeds the '
            '${targetVolume.filesystemFormat} single-file limit (${Formatters.formatBytes(maxFileSize)}).',
          );
        }
      }
    }

    final freeBytes = targetVolume.freeBytes;
    if (operationType == TransferOperationType.copy ||
        sourceVolume.id != targetVolume.id) {
      if (freeBytes != null && totalBytes > freeBytes) {
        throw StorageException(
          StorageErrorCode.insufficientSpace,
          'Insufficient space on ${targetVolume.label}: need ${Formatters.formatBytes(totalBytes)}, '
          'available ${Formatters.formatBytes(freeBytes)}.',
        );
      }
    }

    int completedItems = 0;
    int skippedCount = 0;
    int bytesTransferredBase = 0;
    final verifiedPaths = <String>[];
    ConflictResolution? stickyPolicy;

    // Fast path for top-level same-volume moves when no target conflict exists.
    if (operationType == TransferOperationType.move &&
        sourceVolume.id == targetVolume.id &&
        targetVolume.capabilities.canMove) {
      final remainingEntries = <FileEntry>[];
      for (final entry in entries) {
        cancelToken?.throwIfCancelled();
        final candidateDest = Formatters.joinPath(targetDirectoryPath, entry.name);
        if (candidateDest == entry.path) {
          skippedCount++;
          continue;
        }
        final existing = await dstProvider.stat(targetVolume, candidateDest);
        if (existing == null) {
          final moved = await dstProvider.moveWithinVolume(
            targetVolume,
            entry.path,
            targetDirectoryPath,
            entry.name,
          );
          verifiedPaths.add(moved.path);
          completedItems++;
          onProgress?.call(
            TransferProgress(
              operationType: operationType,
              currentItemName: entry.name,
              completedItems: completedItems,
              totalItems: entries.length,
              bytesTransferred: totalBytes,
              totalBytes: totalBytes,
            ),
          );
        } else {
          remainingEntries.add(entry);
        }
      }
      if (remainingEntries.isEmpty) {
        onProgress?.call(
          TransferProgress(
            operationType: operationType,
            currentItemName: '',
            completedItems: completedItems,
            totalItems: entries.length,
            bytesTransferred: totalBytes,
            totalBytes: totalBytes,
            isCompleted: true,
          ),
        );
        return TransferResult(
          succeededCount: verifiedPaths.length,
          skippedCount: skippedCount,
          verifiedDestinationPaths: verifiedPaths,
        );
      }
      // Fall through only for conflicted items by rebuilding plan for remaining entries.
      planItems.clear();
      for (final entry in remainingEntries) {
        await _collectPlan(
          srcProvider: srcProvider,
          srcVolume: sourceVolume,
          entry: entry,
          targetParent: targetDirectoryPath,
          out: planItems,
          cancelToken: cancelToken,
        );
      }
    }

    final totalSteps = planItems.length;
    final createdSourceDirectoriesToRemove = <String>[];

    for (final item in planItems) {
      cancelToken?.throwIfCancelled();
      final targetPath = Formatters.joinPath(item.targetParentPath, item.entry.name);

      if (item.isDirectory) {
        final existing = await dstProvider.stat(targetVolume, targetPath);
        if (existing == null) {
          await dstProvider.createDirectory(
            targetVolume,
            item.targetParentPath,
            item.entry.name,
          );
        } else if (!existing.isDirectory) {
          throw StorageException(
            StorageErrorCode.alreadyExists,
            'Cannot create folder "${item.entry.name}": a file with that name exists.',
          );
        }
        verifiedPaths.add(targetPath);
        completedItems++;
        if (operationType == TransferOperationType.move) {
          createdSourceDirectoriesToRemove.add(item.entry.path);
        }
        onProgress?.call(
          TransferProgress(
            operationType: operationType,
            currentItemName: item.entry.name,
            completedItems: completedItems,
            totalItems: totalSteps,
            bytesTransferred: bytesTransferredBase,
            totalBytes: totalBytes,
          ),
        );
        continue;
      }

      var resolvedName = item.entry.name;
      var overwrite = false;
      final existing = await dstProvider.stat(targetVolume, targetPath);

      if (existing != null) {
        final decision = stickyPolicy ??
            await resolveConflict(
              ConflictPromptRequest(
                fileName: item.entry.name,
                existingTarget: existing,
                incomingBytes: item.sizeBytes,
              ),
            );
        if (decision.applyToAll) {
          stickyPolicy = decision;
        }
        switch (decision.action) {
          case ConflictAction.replace:
            overwrite = true;
          case ConflictAction.skip:
            skippedCount++;
            completedItems++;
            bytesTransferredBase += item.sizeBytes;
            continue;
          case ConflictAction.rename:
            resolvedName = await generateUniqueName(
              provider: dstProvider,
              volume: targetVolume,
              parentPath: item.targetParentPath,
              desiredName: item.entry.name,
            );
          case ConflictAction.cancel:
            throw const StorageException(
              StorageErrorCode.cancelled,
              'Transfer cancelled at conflict prompt.',
            );
        }
      }

      final writtenEntry = await dstProvider.writeStream(
        targetVolume,
        item.targetParentPath,
        resolvedName,
        srcProvider.openReadStream(
          sourceVolume,
          item.entry.path,
          cancelToken: cancelToken,
        ),
        expectedLength: item.sizeBytes,
        overwrite: overwrite,
        modifiedAt: item.entry.modifiedAt,
        cancelToken: cancelToken,
        onProgress: (written) {
          onProgress?.call(
            TransferProgress(
              operationType: operationType,
              currentItemName: resolvedName,
              completedItems: completedItems,
              totalItems: totalSteps,
              bytesTransferred: bytesTransferredBase + written,
              totalBytes: totalBytes,
            ),
          );
        },
      );

      // Verify destination existence & exact byte size before reporting success or deleting source.
      final verified = await dstProvider.stat(targetVolume, writtenEntry.path);
      if (verified == null || verified.sizeBytes != item.sizeBytes) {
        throw StorageException(
          StorageErrorCode.ioError,
          'Post-transfer verification failed for "${writtenEntry.name}".',
        );
      }

      if (operationType == TransferOperationType.move) {
        await srcProvider.delete(sourceVolume, item.entry.path, recursive: false);
      }

      verifiedPaths.add(verified.path);
      bytesTransferredBase += item.sizeBytes;
      completedItems++;
      onProgress?.call(
        TransferProgress(
          operationType: operationType,
          currentItemName: resolvedName,
          completedItems: completedItems,
          totalItems: totalSteps,
          bytesTransferred: bytesTransferredBase,
          totalBytes: totalBytes,
        ),
      );
    }

    if (operationType == TransferOperationType.move && skippedCount == 0) {
      // Remove source directories deepest-first only when all children moved cleanly.
      for (final dirPath in createdSourceDirectoriesToRemove.reversed) {
        final remaining = await srcProvider.listDirectory(
          sourceVolume,
          dirPath,
          includeHidden: true,
        );
        if (remaining.isEmpty) {
          await srcProvider.delete(sourceVolume, dirPath, recursive: false);
        }
      }
    }

    onProgress?.call(
      TransferProgress(
        operationType: operationType,
        currentItemName: '',
        completedItems: totalSteps,
        totalItems: totalSteps,
        bytesTransferred: bytesTransferredBase,
        totalBytes: totalBytes,
        isCompleted: true,
      ),
    );

    return TransferResult(
      succeededCount: verifiedPaths.length,
      skippedCount: skippedCount,
      verifiedDestinationPaths: verifiedPaths,
    );
  }

  Future<void> _collectPlan({
    required StorageProvider srcProvider,
    required StorageVolumeInfo srcVolume,
    required FileEntry entry,
    required String targetParent,
    required List<_PlannedItem> out,
    CancellationToken? cancelToken,
  }) async {
    cancelToken?.throwIfCancelled();
    if (!entry.isDirectory) {
      out.add(
        _PlannedItem(
          entry: entry,
          targetParentPath: targetParent,
          isDirectory: false,
          sizeBytes: entry.sizeBytes,
        ),
      );
      return;
    }

    out.add(
      _PlannedItem(
        entry: entry,
        targetParentPath: targetParent,
        isDirectory: true,
        sizeBytes: 0,
      ),
    );

    final nextTargetParent = Formatters.joinPath(targetParent, entry.name);
    final children = await srcProvider.listDirectory(
      srcVolume,
      entry.path,
      includeHidden: true,
    );
    for (final child in children) {
      await _collectPlan(
        srcProvider: srcProvider,
        srcVolume: srcVolume,
        entry: child,
        targetParent: nextTargetParent,
        out: out,
        cancelToken: cancelToken,
      );
    }
  }

  void _guardSelfContainment(
    StorageVolumeInfo srcVolume,
    FileEntry entry,
    StorageVolumeInfo dstVolume,
    String targetDirectoryPath,
  ) {
    if (!entry.isDirectory || srcVolume.id != dstVolume.id) return;
    final normalizedEntry = entry.path.endsWith('/')
        ? entry.path
        : '${entry.path}/';
    final normalizedTarget = targetDirectoryPath.endsWith('/')
        ? targetDirectoryPath
        : '$targetDirectoryPath/';
    if (normalizedTarget == normalizedEntry ||
        normalizedTarget.startsWith(normalizedEntry)) {
      throw StorageException(
        StorageErrorCode.invalidPath,
        'Cannot copy or move "${entry.name}" into itself.',
      );
    }
  }

  /// Generates a non-colliding filename such as `report (1).pdf`.
  static Future<String> generateUniqueName({
    required StorageProvider provider,
    required StorageVolumeInfo volume,
    required String parentPath,
    required String desiredName,
  }) async {
    final dot = desiredName.lastIndexOf('.');
    final hasExt = dot > 0 && dot < desiredName.length - 1;
    final stem = hasExt ? desiredName.substring(0, dot) : desiredName;
    final ext = hasExt ? desiredName.substring(dot) : '';

    for (int i = 1; i <= 999; i++) {
      final candidate = '$stem ($i)$ext';
      final existing = await provider.stat(
        volume,
        Formatters.joinPath(parentPath, candidate),
      );
      if (existing == null) return candidate;
    }
    throw const StorageException(
      StorageErrorCode.alreadyExists,
      'Could not find a unique filename after 999 attempts.',
    );
  }
}

class _PlannedItem {
  final FileEntry entry;
  final String targetParentPath;
  final bool isDirectory;
  final int sizeBytes;

  const _PlannedItem({
    required this.entry,
    required this.targetParentPath,
    required this.isDirectory,
    required this.sizeBytes,
  });
}
