import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:saf_stream/saf_stream.dart';
import 'package:saf_util/saf_util.dart';
import 'package:saf_util/saf_util_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/storage_exception.dart';
import '../../core/utils/formatters.dart';
import '../domain/file_entry.dart';
import '../domain/storage_provider.dart';
import '../domain/storage_volume.dart';
import '../domain/transfer_models.dart';

/// Storage provider backed by Android Storage Access Framework (`saf_util` + `saf_stream`).
/// Used for OS-mounted FAT32 / exFAT USB drives, SD cards, and user-linked folders.
class SafStorageProvider implements StorageProvider {
  static const String _prefsKey = 'saf_persisted_grants_v1';

  final SafUtil _safUtil;
  final SafStream _safStream;

  SafStorageProvider({
    SafUtil? safUtil,
    SafStream? safStream,
  })  : _safUtil = safUtil ?? SafUtil(),
        _safStream = safStream ?? SafStream();

  @override
  bool canHandleVolume(StorageVolumeInfo volume) =>
      volume.providerKind == StorageProviderKind.saf;

  Future<StorageVolumeInfo?> linkNewDirectory({
    String? initialUri,
    String? customLabel,
    String filesystemFormat = 'SAF',
    bool isUsb = false,
    bool isSdCard = false,
  }) async {
    final picked = await _safUtil.pickDirectory(
      initialUri: initialUri,
      writePermission: true,
      persistablePermission: true,
    );
    if (picked == null) return null;
    return registerPersistedTreeUri(
      picked.uri,
      label: customLabel ?? (picked.name.isNotEmpty ? picked.name : 'External Folder'),
      filesystemFormat: filesystemFormat,
      isUsb: isUsb,
      isSdCard: isSdCard,
    );
  }

  Future<StorageVolumeInfo> registerPersistedTreeUri(
    String treeUri, {
    required String label,
    String filesystemFormat = 'SAF',
    bool isUsb = false,
    bool isSdCard = false,
  }) async {
    final grants = await _loadGrants();
    final id = 'saf:${treeUri.hashCode}';
    grants.removeWhere((g) => g['rootUri'] == treeUri);
    grants.add({
      'id': id,
      'label': label,
      'rootUri': treeUri,
      'filesystemFormat': filesystemFormat,
      'isUsb': isUsb,
      'isSdCard': isSdCard,
    });
    await _saveGrants(grants);
    return _volumeFromGrant(grants.last, hasPermission: true);
  }

  Future<void> unlinkGrant(String volumeId) async {
    final grants = await _loadGrants();
    final target = grants.where((g) => g['id'] == volumeId).toList();
    for (final item in target) {
      final uri = item['rootUri'] as String?;
      if (uri != null) {
        try {
          await _safUtil.releasePersistedPermission(uri, read: true, write: true);
        } catch (_) {}
      }
    }
    grants.removeWhere((g) => g['id'] == volumeId);
    await _saveGrants(grants);
  }

  @override
  Future<List<StorageVolumeInfo>> listVolumes() async {
    final grants = await _loadGrants();
    final volumes = <StorageVolumeInfo>[];
    for (final grant in grants) {
      final uri = grant['rootUri'] as String? ?? '';
      if (uri.isEmpty) continue;
      bool hasWrite = true;
      try {
        hasWrite = await _safUtil.hasPersistedPermission(
          uri,
          checkRead: true,
          checkWrite: true,
        );
      } on MissingPluginException {
        hasWrite = false;
      } catch (_) {
        hasWrite = false;
      }
      volumes.add(_volumeFromGrant(grant, hasPermission: hasWrite));
    }
    return volumes;
  }

  @override
  Future<List<FileEntry>> listDirectory(
    StorageVolumeInfo volume,
    String path, {
    bool includeHidden = false,
  }) async {
    final dirDoc = await _resolveDocument(volume, path, isDir: true);
    if (dirDoc == null || !dirDoc.isDir) {
      throw StorageException(
        StorageErrorCode.notFound,
        'SAF directory not found: $path',
      );
    }

    final children = await _safUtil.list(dirDoc.uri);
    final entries = <FileEntry>[];
    for (final child in children) {
      final isHidden = child.name.startsWith('.');
      if (!includeHidden && isHidden) continue;
      final relPath = Formatters.joinPath(path, child.name);
      entries.add(_toFileEntry(volume, relPath, child));
    }
    return entries;
  }

  @override
  Future<FileEntry?> stat(StorageVolumeInfo volume, String path) async {
    final doc = await _resolveDocument(volume, path);
    if (doc == null) return null;
    return _toFileEntry(volume, path, doc);
  }

  @override
  Future<FileEntry> createDirectory(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) async {
    final parentDoc = await _resolveDocument(volume, parentPath, isDir: true);
    if (parentDoc == null) {
      throw StorageException(
        StorageErrorCode.notFound,
        'Parent directory not found: $parentPath',
      );
    }
    final existing = await _safUtil.child(parentDoc.uri, [name]);
    if (existing != null) {
      throw StorageException(
        StorageErrorCode.alreadyExists,
        'Folder "$name" already exists.',
      );
    }
    final created = await _safUtil.mkdirp(parentDoc.uri, [name]);
    return _toFileEntry(volume, Formatters.joinPath(parentPath, created.name), created);
  }

  @override
  Future<FileEntry> createFile(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) async {
    return writeStream(
      volume,
      parentPath,
      name,
      const Stream<List<int>>.empty(),
      expectedLength: 0,
      overwrite: false,
    );
  }

  @override
  Future<FileEntry> rename(
    StorageVolumeInfo volume,
    String path,
    String newName,
  ) async {
    final doc = await _resolveDocument(volume, path);
    if (doc == null) {
      throw StorageException(StorageErrorCode.notFound, 'Item not found: $path');
    }
    final renamed = await _safUtil.rename(doc.uri, doc.isDir, newName);
    final newPath = Formatters.joinPath(Formatters.parentPath(path), renamed.name);
    return _toFileEntry(volume, newPath, renamed);
  }

  @override
  Future<void> delete(
    StorageVolumeInfo volume,
    String path, {
    bool recursive = true,
  }) async {
    final doc = await _resolveDocument(volume, path);
    if (doc == null) {
      throw StorageException(StorageErrorCode.notFound, 'Item not found: $path');
    }
    await _safUtil.delete(doc.uri, doc.isDir);
  }

  @override
  Future<FileEntry> moveWithinVolume(
    StorageVolumeInfo volume,
    String sourcePath,
    String targetParentPath,
    String newName,
  ) async {
    final srcDoc = await _resolveDocument(volume, sourcePath);
    if (srcDoc == null) {
      throw StorageException(StorageErrorCode.notFound, 'Source not found: $sourcePath');
    }
    final oldParent = await _resolveDocument(
      volume,
      Formatters.parentPath(sourcePath),
      isDir: true,
    );
    final newParent = await _resolveDocument(volume, targetParentPath, isDir: true);
    if (oldParent == null || newParent == null) {
      throw const StorageException(
        StorageErrorCode.notFound,
        'Target parent directory not found.',
      );
    }

    var moved = await _safUtil.moveTo(
      srcDoc.uri,
      srcDoc.isDir,
      oldParent.uri,
      newParent.uri,
    );
    if (moved.name != newName) {
      moved = await _safUtil.rename(moved.uri, moved.isDir, newName);
    }
    return _toFileEntry(
      volume,
      Formatters.joinPath(targetParentPath, moved.name),
      moved,
    );
  }

  @override
  Stream<List<int>> openReadStream(
    StorageVolumeInfo volume,
    String path, {
    int offset = 0,
    CancellationToken? cancelToken,
  }) async* {
    final doc = await _resolveDocument(volume, path, isDir: false);
    if (doc == null || doc.isDir) {
      throw StorageException(StorageErrorCode.notFound, 'File not found: $path');
    }
    final stream = await _safStream.readFileStream(
      doc.uri,
      bufferSize: 256 * 1024,
      start: offset > 0 ? offset : null,
    );
    await for (final chunk in stream) {
      cancelToken?.throwIfCancelled();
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
    final parentDoc = await _resolveDocument(volume, parentPath, isDir: true);
    if (parentDoc == null) {
      throw StorageException(
        StorageErrorCode.notFound,
        'Parent folder not found: $parentPath',
      );
    }
    if (!overwrite) {
      final existing = await _safUtil.child(parentDoc.uri, [fileName]);
      if (existing != null) {
        throw StorageException(
          StorageErrorCode.alreadyExists,
          'File "$fileName" already exists.',
        );
      }
    }

    final writeInfo = await _safStream.startWriteStream(
      parentDoc.uri,
      fileName,
      _guessMimeType(fileName),
      overwrite: overwrite,
    );
    int written = 0;
    bool committed = false;

    try {
      await for (final chunk in data) {
        cancelToken?.throwIfCancelled();
        final bytes = chunk is Uint8List ? chunk : Uint8List.fromList(chunk);
        await _safStream.writeChunk(writeInfo.session, bytes);
        written += bytes.length;
        onProgress?.call(written);
      }
      await _safStream.endWriteStream(writeInfo.session);
      committed = true;

      if (expectedLength != null && written != expectedLength) {
        throw StorageException(
          StorageErrorCode.ioError,
          'SAF write size mismatch ($written != $expectedLength).',
        );
      }

      final actualName = writeInfo.fileResult.fileName ?? fileName;
      final destPath = Formatters.joinPath(parentPath, actualName);
      final verified = await _safUtil.stat(
        writeInfo.fileResult.uri.toString(),
        false,
      );
      return FileEntry(
        id: '${volume.id}:$destPath',
        volumeId: volume.id,
        path: destPath,
        name: actualName,
        isDirectory: false,
        sizeBytes: verified?.length ?? written,
        modifiedAt: verified != null && verified.lastModified > 0
            ? DateTime.fromMillisecondsSinceEpoch(verified.lastModified)
            : DateTime.now(),
        externalUri: writeInfo.fileResult.uri.toString(),
      );
    } catch (e) {
      if (!committed) {
        try {
          await _safStream.endWriteStream(writeInfo.session);
        } catch (_) {}
        try {
          await _safUtil.delete(writeInfo.fileResult.uri.toString(), false);
        } catch (_) {}
      }
      rethrow;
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
          await walk(item.path);
          if (results.length >= 250) return;
        }
      }
    }

    await walk(rootPath);
    return results;
  }

  @override
  Future<void> ejectVolume(StorageVolumeInfo volume) async {
    // OS-managed SAF volumes are unmounted by Android system settings.
  }

  Future<SafDocumentFile?> _resolveDocument(
    StorageVolumeInfo volume,
    String path, {
    bool? isDir,
  }) async {
    if (path.isEmpty || path == '/') {
      return _safUtil.stat(volume.rootPath, true);
    }
    final segments = path
        .split('/')
        .where((s) => s.isNotEmpty)
        .toList(growable: false);
    if (segments.isEmpty) {
      return _safUtil.stat(volume.rootPath, true);
    }
    final doc = await _safUtil.child(volume.rootPath, segments);
    if (doc == null) return null;
    if (isDir != null && doc.isDir != isDir) return null;
    return doc;
  }

  FileEntry _toFileEntry(
    StorageVolumeInfo volume,
    String virtualPath,
    SafDocumentFile doc,
  ) {
    return FileEntry(
      id: '${volume.id}:$virtualPath',
      volumeId: volume.id,
      path: virtualPath,
      name: doc.name,
      isDirectory: doc.isDir,
      sizeBytes: doc.isDir || doc.length < 0 ? 0 : doc.length,
      modifiedAt: doc.lastModified > 0
          ? DateTime.fromMillisecondsSinceEpoch(doc.lastModified)
          : null,
      isHidden: doc.name.startsWith('.'),
      externalUri: doc.uri,
    );
  }

  StorageVolumeInfo _volumeFromGrant(
    Map<String, dynamic> grant, {
    required bool hasPermission,
  }) {
    final format = grant['filesystemFormat'] as String? ?? 'SAF';
    return StorageVolumeInfo(
      id: grant['id'] as String,
      label: grant['label'] as String? ?? 'External Storage',
      providerKind: StorageProviderKind.saf,
      filesystemFormat: format,
      rootPath: grant['rootUri'] as String,
      isRemovable: true,
      isUsb: grant['isUsb'] as bool? ?? false,
      isSdCard: grant['isSdCard'] as bool? ?? false,
      status: hasPermission
          ? VolumeConnectionStatus.mounted
          : VolumeConnectionStatus.requiresPermission,
      statusMessage: hasPermission
          ? 'Accessed via Android SAF'
          : 'Persisted SAF permission expired; re-grant access.',
      capabilities: StorageCapabilities(
        canRead: hasPermission,
        canWrite: hasPermission,
        canCreateFolder: hasPermission,
        canCreateFile: hasPermission,
        canRename: hasPermission,
        canMove: hasPermission,
        canCopy: hasPermission,
        canDelete: hasPermission,
        canStreamRandomAccess: hasPermission,
        maxFileSizeBytes:
            format.toUpperCase() == 'FAT32' ? 0xFFFFFFFF : null,
      ),
    );
  }

  Future<List<Map<String, dynamic>>> _loadGrants() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_prefsKey);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List) return [];
    return decoded
        .whereType<Map<dynamic, dynamic>>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList();
  }

  Future<void> _saveGrants(List<Map<String, dynamic>> grants) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKey, jsonEncode(grants));
  }

  String _guessMimeType(String fileName) {
    final ext = Formatters.fileExtension(fileName);
    return switch (ext) {
      'txt' || 'log' || 'md' => 'text/plain',
      'json' => 'application/json',
      'pdf' => 'application/pdf',
      'zip' => 'application/zip',
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'mp4' => 'video/mp4',
      'mp3' => 'audio/mpeg',
      'apk' => 'application/vnd.android.package-archive',
      _ => 'application/octet-stream',
    };
  }
}
