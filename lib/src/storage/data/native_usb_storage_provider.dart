import 'dart:async';
import 'dart:typed_data';

import '../../core/errors/storage_exception.dart';
import '../../core/utils/formatters.dart';
import '../domain/file_entry.dart';
import '../domain/storage_provider.dart';
import '../domain/storage_volume.dart';
import '../domain/transfer_models.dart';
import 'native_storage_bridge.dart';

/// Storage provider for USB OTG volumes accessed directly via USB Host API (`libaums` + `libntfs-3g`).
class NativeUsbStorageProvider implements StorageProvider {
  static const int _chunkSize = 256 * 1024;
  final NativeStorageBridge _bridge;

  NativeUsbStorageProvider(this._bridge);

  @override
  bool canHandleVolume(StorageVolumeInfo volume) =>
      volume.providerKind == StorageProviderKind.usbFat32 ||
      volume.providerKind == StorageProviderKind.usbNtfs ||
      volume.providerKind == StorageProviderKind.usbExfat;

  @override
  Future<List<StorageVolumeInfo>> listVolumes() async {
    final overview = await _bridge.getStorageOverview();
    return overview.volumes.where(canHandleVolume).toList();
  }

  @override
  Future<List<FileEntry>> listDirectory(
    StorageVolumeInfo volume,
    String path, {
    bool includeHidden = false,
  }) {
    return _bridge.listUsbDirectory(
      volume.id,
      path,
      includeHidden: includeHidden,
    );
  }

  @override
  Future<FileEntry?> stat(StorageVolumeInfo volume, String path) {
    return _bridge.statUsbEntry(volume.id, path);
  }

  @override
  Future<FileEntry> createDirectory(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) {
    return _bridge.createUsbDirectory(volume.id, parentPath, name);
  }

  @override
  Future<FileEntry> createFile(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) {
    return _bridge.createUsbFile(volume.id, parentPath, name);
  }

  @override
  Future<FileEntry> rename(
    StorageVolumeInfo volume,
    String path,
    String newName,
  ) {
    return _bridge.renameUsbEntry(volume.id, path, newName);
  }

  @override
  Future<void> delete(
    StorageVolumeInfo volume,
    String path, {
    bool recursive = true,
  }) {
    return _bridge.deleteUsbEntry(volume.id, path, recursive: recursive);
  }

  @override
  Future<FileEntry> moveWithinVolume(
    StorageVolumeInfo volume,
    String sourcePath,
    String targetParentPath,
    String newName,
  ) {
    return _bridge.moveUsbEntry(
      volume.id,
      sourcePath,
      targetParentPath,
      newName,
    );
  }

  @override
  Stream<List<int>> openReadStream(
    StorageVolumeInfo volume,
    String path, {
    int offset = 0,
    CancellationToken? cancelToken,
  }) async* {
    final info = await stat(volume, path);
    if (info == null || info.isDirectory) {
      throw StorageException(
        StorageErrorCode.notFound,
        'File not found on USB volume: $path',
      );
    }

    int cursor = offset;
    final totalSize = info.sizeBytes;
    while (cursor < totalSize) {
      cancelToken?.throwIfCancelled();
      final remaining = totalSize - cursor;
      final toRead = remaining < _chunkSize ? remaining : _chunkSize;
      final chunk = await _bridge.readUsbFileChunk(
        volume.id,
        path,
        offset: cursor,
        length: toRead,
      );
      if (chunk.isEmpty) break;
      cursor += chunk.length;
      yield chunk;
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
    final sessionId = await _bridge.openUsbWriteSession(
      volume.id,
      parentPath,
      fileName,
      overwrite: overwrite,
    );

    int written = 0;
    bool committed = false;
    try {
      await for (final chunk in data) {
        cancelToken?.throwIfCancelled();
        if (chunk.isEmpty) continue;
        final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
        await _bridge.writeUsbChunk(sessionId, bytes);
        written += bytes.length;
        onProgress?.call(written);
      }

      if (expectedLength != null && written != expectedLength) {
        throw StorageException(
          StorageErrorCode.ioError,
          'Written byte count mismatch ($written != $expectedLength).',
        );
      }

      final entry = await _bridge.commitUsbWriteSession(
        volume.id,
        sessionId,
        modifiedMs: modifiedAt?.millisecondsSinceEpoch,
      );
      committed = true;
      return entry;
    } finally {
      if (!committed) {
        await _bridge.abortUsbWriteSession(sessionId);
      }
    }
  }

  @override
  Future<int> calculateFolderSize(
    StorageVolumeInfo volume,
    String path, {
    CancellationToken? cancelToken,
  }) async {
    final children = await listDirectory(volume, path, includeHidden: true);
    int total = 0;
    for (final child in children) {
      cancelToken?.throwIfCancelled();
      if (child.isDirectory) {
        total += await calculateFolderSize(
          volume,
          child.path,
          cancelToken: cancelToken,
        );
      } else {
        total += child.sizeBytes;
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
    final lower = query.trim().toLowerCase();
    if (lower.isEmpty) return const [];
    final results = <FileEntry>[];

    Future<void> walk(String dirPath) async {
      final children = await listDirectory(
        volume,
        dirPath,
        includeHidden: includeHidden,
      );
      for (final item in children) {
        cancelToken?.throwIfCancelled();
        if (item.name.toLowerCase().contains(lower)) {
          results.add(item);
          if (results.length >= 250) return;
        }
        if (item.isDirectory) {
          await walk(Formatters.joinPath(dirPath, item.name));
          if (results.length >= 250) return;
        }
      }
    }

    await walk(rootPath);
    return results;
  }

  @override
  Future<void> ejectVolume(StorageVolumeInfo volume) async {
    final deviceId = volume.usbDeviceId;
    if (deviceId != null) {
      await _bridge.ejectUsbDevice(deviceId);
    }
  }
}
