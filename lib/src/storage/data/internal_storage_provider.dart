import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as p;

import '../../core/errors/storage_exception.dart';
import '../../core/utils/formatters.dart';
import '../domain/file_entry.dart';
import '../domain/storage_provider.dart';
import '../domain/storage_volume.dart';
import '../domain/transfer_models.dart';
import 'native_storage_bridge.dart';

/// Storage provider for Android internal storage and direct mounted paths via `dart:io`.
class InternalStorageProvider implements StorageProvider {
  final NativeStorageBridge? _bridge;
  final List<StorageVolumeInfo> Function()? _overrideVolumes;

  InternalStorageProvider({
    this._bridge,
    this._overrideVolumes,
  });

  @override
  bool canHandleVolume(StorageVolumeInfo volume) =>
      volume.providerKind == StorageProviderKind.internal;

  @override
  Future<List<StorageVolumeInfo>> listVolumes() async {
    if (_overrideVolumes != null) return _overrideVolumes();
    if (_bridge != null) {
      final overview = await _bridge.getStorageOverview();
      return overview.volumes
          .where((v) => v.providerKind == StorageProviderKind.internal)
          .toList();
    }
    return const [];
  }

  @override
  Future<List<FileEntry>> listDirectory(
    StorageVolumeInfo volume,
    String path, {
    bool includeHidden = false,
  }) async {
    final dirPath = _resolvePhysicalPath(volume, path);
    final dir = Directory(dirPath);
    if (!await dir.exists()) {
      throw StorageException(
        StorageErrorCode.notFound,
        'Folder does not exist: $path',
      );
    }

    final entries = <FileEntry>[];
    try {
      await for (final entity in dir.list(followLinks: false)) {
        final name = p.basename(entity.path);
        final isHidden = name.startsWith('.');
        if (!includeHidden && isHidden) continue;

        final stat = await entity.stat();
        final isDir = stat.type == FileSystemEntityType.directory;
        final relPath = _toVirtualPath(volume, entity.path);

        entries.add(
          FileEntry(
            id: '${volume.id}:$relPath',
            volumeId: volume.id,
            path: relPath,
            name: name,
            isDirectory: isDir,
            sizeBytes: isDir ? 0 : stat.size,
            modifiedAt: stat.modified,
            isHidden: isHidden,
          ),
        );
      }
      return entries;
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<FileEntry?> stat(StorageVolumeInfo volume, String path) async {
    final fullPath = _resolvePhysicalPath(volume, path);
    final type = await FileSystemEntity.type(fullPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) return null;

    final stat = await FileStat.stat(fullPath);
    final relPath = _toVirtualPath(volume, fullPath);
    final name = Formatters.baseName(relPath);
    return FileEntry(
      id: '${volume.id}:$relPath',
      volumeId: volume.id,
      path: relPath,
      name: name,
      isDirectory: type == FileSystemEntityType.directory,
      sizeBytes: type == FileSystemEntityType.directory ? 0 : stat.size,
      modifiedAt: stat.modified,
      isHidden: name.startsWith('.'),
    );
  }

  @override
  Future<FileEntry> createDirectory(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) async {
    _validateEntryName(name);
    final targetVirtual = Formatters.joinPath(parentPath, name);
    final fullPath = _resolvePhysicalPath(volume, targetVirtual);
    final dir = Directory(fullPath);
    if (await dir.exists() || await File(fullPath).exists()) {
      throw StorageException(
        StorageErrorCode.alreadyExists,
        'An item named "$name" already exists.',
      );
    }
    try {
      await dir.create(recursive: false);
      final entry = await stat(volume, targetVirtual);
      if (entry == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Created folder could not be verified.',
        );
      }
      return entry;
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<FileEntry> createFile(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) async {
    _validateEntryName(name);
    final targetVirtual = Formatters.joinPath(parentPath, name);
    final fullPath = _resolvePhysicalPath(volume, targetVirtual);
    final file = File(fullPath);
    if (await file.exists() || await Directory(fullPath).exists()) {
      throw StorageException(
        StorageErrorCode.alreadyExists,
        'An item named "$name" already exists.',
      );
    }
    try {
      await file.create(recursive: false);
      final entry = await stat(volume, targetVirtual);
      if (entry == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Created file could not be verified.',
        );
      }
      return entry;
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<FileEntry> rename(
    StorageVolumeInfo volume,
    String path,
    String newName,
  ) async {
    _validateEntryName(newName);
    final parentVirtual = Formatters.parentPath(path);
    return moveWithinVolume(volume, path, parentVirtual, newName);
  }

  @override
  Future<void> delete(
    StorageVolumeInfo volume,
    String path, {
    bool recursive = true,
  }) async {
    if (path == '/' || path.isEmpty) {
      throw const StorageException(
        StorageErrorCode.invalidPath,
        'Cannot delete storage root directory.',
      );
    }
    final fullPath = _resolvePhysicalPath(volume, path);
    final type = await FileSystemEntity.type(fullPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      throw StorageException(
        StorageErrorCode.notFound,
        'Item not found: $path',
      );
    }
    try {
      if (type == FileSystemEntityType.directory) {
        await Directory(fullPath).delete(recursive: recursive);
      } else {
        await File(fullPath).delete();
      }
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<FileEntry> moveWithinVolume(
    StorageVolumeInfo volume,
    String sourcePath,
    String targetParentPath,
    String newName,
  ) async {
    _validateEntryName(newName);
    final srcFull = _resolvePhysicalPath(volume, sourcePath);
    final dstVirtual = Formatters.joinPath(targetParentPath, newName);
    final dstFull = _resolvePhysicalPath(volume, dstVirtual);

    final srcType = await FileSystemEntity.type(srcFull, followLinks: false);
    if (srcType == FileSystemEntityType.notFound) {
      throw StorageException(
        StorageErrorCode.notFound,
        'Source not found: $sourcePath',
      );
    }
    final dstType = await FileSystemEntity.type(dstFull, followLinks: false);
    if (dstType != FileSystemEntityType.notFound) {
      throw StorageException(
        StorageErrorCode.alreadyExists,
        'Destination already exists: $dstVirtual',
      );
    }

    try {
      if (srcType == FileSystemEntityType.directory) {
        await Directory(srcFull).rename(dstFull);
      } else {
        await File(srcFull).rename(dstFull);
      }
      final updated = await stat(volume, dstVirtual);
      if (updated == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Moved item could not be verified.',
        );
      }
      return updated;
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Stream<List<int>> openReadStream(
    StorageVolumeInfo volume,
    String path, {
    int offset = 0,
    CancellationToken? cancelToken,
  }) async* {
    final fullPath = _resolvePhysicalPath(volume, path);
    final file = File(fullPath);
    if (!await file.exists()) {
      throw StorageException(
        StorageErrorCode.notFound,
        'File not found: $path',
      );
    }
    try {
      await for (final chunk in file.openRead(offset)) {
        cancelToken?.throwIfCancelled();
        yield chunk;
      }
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    }
  }

  @override
  Future<FileEntry> writeStream(
    StorageVolumeInfo volume,
    String parentPath,
    String fileName,
    Stream<List<int>> data, {
    int? expectedLength,
    bool overwrite = false,
    DateTime? modifiedAt,
    CancellationToken? cancelToken,
    void Function(int bytesWritten)? onProgress,
  }) async {
    _validateEntryName(fileName);
    final dstVirtual = Formatters.joinPath(parentPath, fileName);
    final dstFull = _resolvePhysicalPath(volume, dstVirtual);
    final dstFile = File(dstFull);

    if (!overwrite && await dstFile.exists()) {
      throw StorageException(
        StorageErrorCode.alreadyExists,
        'File already exists: $fileName',
      );
    }

    final tmpFull = '$dstFull.novafiles.tmp.${DateTime.now().microsecondsSinceEpoch}';
    final tmpFile = File(tmpFull);
    IOSink? sink;
    int written = 0;

    try {
      sink = tmpFile.openWrite();
      await for (final chunk in data) {
        cancelToken?.throwIfCancelled();
        sink.add(chunk);
        written += chunk.length;
        onProgress?.call(written);
      }
      await sink.flush();
      await sink.close();
      sink = null;

      if (expectedLength != null && written != expectedLength) {
        throw StorageException(
          StorageErrorCode.ioError,
          'Write size mismatch ($written != $expectedLength).',
        );
      }

      if (overwrite && await dstFile.exists()) {
        await dstFile.delete();
      }
      await tmpFile.rename(dstFull);
      if (modifiedAt != null) {
        try {
          await File(dstFull).setLastModified(modifiedAt);
        } catch (_) {}
      }

      final result = await stat(volume, dstVirtual);
      if (result == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Written file could not be verified.',
        );
      }
      return result;
    } on FileSystemException catch (e) {
      throw _mapFsError(e);
    } finally {
      if (sink != null) {
        await sink.close();
      }
      if (await tmpFile.exists()) {
        try {
          await tmpFile.delete();
        } catch (_) {}
      }
    }
  }

  @override
  Future<int> calculateFolderSize(
    StorageVolumeInfo volume,
    String path, {
    CancellationToken? cancelToken,
  }) async {
    final fullPath = _resolvePhysicalPath(volume, path);
    final dir = Directory(fullPath);
    if (!await dir.exists()) {
      final f = File(fullPath);
      if (await f.exists()) return f.length();
      return 0;
    }
    int total = 0;
    await for (final entity in dir.list(recursive: true, followLinks: false)) {
      cancelToken?.throwIfCancelled();
      if (entity is File) {
        total += await entity.length();
      }
    }
    return total;
  }

  @override
  Future<List<FileEntry>> search(
    StorageVolumeInfo volume,
    String rootPath,
    String query, {
    bool includeHidden = false,
    CancellationToken? cancelToken,
  }) async {
    final normalizedQuery = query.trim().toLowerCase();
    if (normalizedQuery.isEmpty) return const [];

    final fullRoot = _resolvePhysicalPath(volume, rootPath);
    final dir = Directory(fullRoot);
    if (!await dir.exists()) return const [];

    final matches = <FileEntry>[];
    await _walkSearch(
      volume: volume,
      directory: dir,
      queryLower: normalizedQuery,
      includeHidden: includeHidden,
      cancelToken: cancelToken,
      results: matches,
    );
    return matches;
  }

  Future<void> _walkSearch({
    required StorageVolumeInfo volume,
    required Directory directory,
    required String queryLower,
    required bool includeHidden,
    required CancellationToken? cancelToken,
    required List<FileEntry> results,
  }) async {
    try {
      await for (final entity in directory.list(followLinks: false)) {
        cancelToken?.throwIfCancelled();
        final name = p.basename(entity.path);
        final isHidden = name.startsWith('.');
        if (!includeHidden && isHidden) continue;

        final stat = await entity.stat();
        final isDir = stat.type == FileSystemEntityType.directory;
        if (name.toLowerCase().contains(queryLower)) {
          final relPath = _toVirtualPath(volume, entity.path);
          results.add(
            FileEntry(
              id: '${volume.id}:$relPath',
              volumeId: volume.id,
              path: relPath,
              name: name,
              isDirectory: isDir,
              sizeBytes: isDir ? 0 : stat.size,
              modifiedAt: stat.modified,
              isHidden: isHidden,
            ),
          );
          if (results.length >= 300) return;
        }
        if (isDir) {
          await _walkSearch(
            volume: volume,
            directory: Directory(entity.path),
            queryLower: queryLower,
            includeHidden: includeHidden,
            cancelToken: cancelToken,
            results: results,
          );
          if (results.length >= 300) return;
        }
      }
    } on FileSystemException {
      // Skip restricted Android subdirectories (e.g., Android/data) while keeping search resilient.
    }
  }

  @override
  Future<void> ejectVolume(StorageVolumeInfo volume) async {
    // Internal storage cannot be ejected.
  }

  String _resolvePhysicalPath(StorageVolumeInfo volume, String virtualPath) {
    final rootNormalized = p.normalize(p.absolute(volume.rootPath));
    final trimmed = virtualPath.trim();
    if (trimmed.isEmpty || trimmed == '/') return rootNormalized;

    final relative = trimmed.startsWith('/') ? trimmed.substring(1) : trimmed;
    final resolved = p.normalize(p.absolute(p.join(rootNormalized, relative)));
    if (resolved != rootNormalized &&
        !p.isWithin(rootNormalized.toLowerCase(), resolved.toLowerCase())) {
      throw const StorageException(
        StorageErrorCode.invalidPath,
        'Path escapes storage volume boundary.',
      );
    }
    return resolved;
  }

  String _toVirtualPath(StorageVolumeInfo volume, String physicalPath) {
    final rootNormalized = p.normalize(p.absolute(volume.rootPath));
    final rel = p.relative(p.normalize(p.absolute(physicalPath)), from: rootNormalized);
    if (rel == '.' || rel.isEmpty) return '/';
    return '/${rel.replaceAll('\\', '/')}';
  }

  void _validateEntryName(String name) {
    if (name.isEmpty ||
        name == '.' ||
        name == '..' ||
        name.contains('/') ||
        name.contains('\\')) {
      throw StorageException(
        StorageErrorCode.invalidPath,
        'Invalid filename: "$name"',
      );
    }
  }

  StorageException _mapFsError(FileSystemException e) {
    final osCode = e.osError?.errorCode;
    final msg = '${e.message} ${e.osError?.message ?? ''}'.toLowerCase();
    if (osCode == 13 || msg.contains('permission denied') || msg.contains('operation not permitted')) {
      return StorageException(
        StorageErrorCode.permissionDenied,
        'Permission denied. Grant All Files Access for full internal storage management.',
        cause: e,
      );
    }
    if (osCode == 28 || msg.contains('no space left')) {
      return StorageException(
        StorageErrorCode.insufficientSpace,
        'Insufficient storage space.',
        cause: e,
      );
    }
    if (osCode == 2 || msg.contains('no such file')) {
      return StorageException(
        StorageErrorCode.notFound,
        'File or folder not found.',
        cause: e,
      );
    }
    return StorageException(
      StorageErrorCode.ioError,
      e.osError?.message ?? e.message,
      cause: e,
    );
  }
}
