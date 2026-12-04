import 'dart:async';
import 'dart:ui';

import '../../core/errors/storage_exception.dart';
import '../data/native_storage_bridge.dart';
import '../data/saf_storage_provider.dart';
import '../domain/file_entry.dart';
import '../domain/storage_provider.dart';
import '../domain/storage_volume.dart';
import '../domain/transfer_models.dart';

/// Unified repository routing operations to the matching `StorageProvider`.
class StorageRepository {
  final NativeStorageBridge bridge;
  final SafStorageProvider safProvider;
  final List<StorageProvider> _providers;

  /// Optional hook invoked right before opening an external Android permission
  /// dialog, SAF picker, or third-party chooser so App Lock won't falsely trigger.
  VoidCallback? onSystemPromptLaunched;

  StorageRepository({
    required this.bridge,
    required this.safProvider,
    required List<StorageProvider> providers,
    this.onSystemPromptLaunched,
  }) : _providers = List.unmodifiable(providers);

  StorageProvider providerFor(StorageVolumeInfo volume) {
    for (final provider in _providers) {
      if (provider.canHandleVolume(volume)) return provider;
    }
    throw StorageException(
      StorageErrorCode.unsupportedFilesystem,
      'No storage provider available for ${volume.filesystemFormat} (${volume.providerKind.name}).',
    );
  }

  Stream<UsbHardwareEvent> hardwareEvents() => bridge.hardwareEvents();

  Future<StorageOverviewSnapshot> loadOverview() async {
    final native = await bridge.getStorageOverview();
    final safVolumes = await safProvider.listVolumes();

    final seenIds = <String>{};
    final merged = <StorageVolumeInfo>[];
    for (final vol in [...native.volumes, ...safVolumes]) {
      if (seenIds.add(vol.id)) {
        merged.add(vol);
      }
    }

    return StorageOverviewSnapshot(
      permissions: native.permissions,
      volumes: merged,
      usbDevices: native.usbDevices,
    );
  }

  Future<List<FileEntry>> listDirectory(
    StorageVolumeInfo volume,
    String path, {
    bool includeHidden = false,
  }) {
    return providerFor(volume).listDirectory(
      volume,
      path,
      includeHidden: includeHidden,
    );
  }

  Future<FileEntry?> stat(StorageVolumeInfo volume, String path) {
    return providerFor(volume).stat(volume, path);
  }

  Future<FileEntry> createDirectory(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) {
    _ensureWriteAllowed(volume);
    return providerFor(volume).createDirectory(volume, parentPath, name);
  }

  Future<FileEntry> createFile(
    StorageVolumeInfo volume,
    String parentPath,
    String name,
  ) {
    _ensureWriteAllowed(volume);
    return providerFor(volume).createFile(volume, parentPath, name);
  }

  Future<FileEntry> rename(
    StorageVolumeInfo volume,
    String path,
    String newName,
  ) {
    _ensureWriteAllowed(volume);
    return providerFor(volume).rename(volume, path, newName);
  }

  Future<void> delete(
    StorageVolumeInfo volume,
    String path, {
    bool recursive = true,
  }) {
    _ensureWriteAllowed(volume);
    return providerFor(volume).delete(volume, path, recursive: recursive);
  }

  Future<int> calculateFolderSize(
    StorageVolumeInfo volume,
    String path, {
    CancellationToken? cancelToken,
  }) {
    return providerFor(volume).calculateFolderSize(
      volume,
      path,
      cancelToken: cancelToken,
    );
  }

  Future<List<FileEntry>> search(
    StorageVolumeInfo volume,
    String rootPath,
    String query, {
    bool includeHidden = false,
    CancellationToken? cancelToken,
  }) {
    return providerFor(volume).search(
      volume,
      rootPath,
      query,
      includeHidden: includeHidden,
      cancelToken: cancelToken,
    );
  }

  Future<List<FileEntry>> queryCategory(
    FileCategory category, {
    int limit = 250,
    int largeFileMinBytes = 50 * 1024 * 1024,
    bool largeFilesOnly = false,
  }) {
    return bridge.queryMediaCategory(
      category,
      limit: limit,
      largeFileMinBytes: largeFileMinBytes,
      largeFilesOnly: largeFilesOnly,
    );
  }

  Future<List<StorageVolumeInfo>> mountUsbDevice(
    int deviceId, {
    bool forceReadWriteNtfs = false,
  }) async {
    onSystemPromptLaunched?.call();
    final granted = await bridge.requestUsbPermission(deviceId);
    if (!granted) {
      throw const StorageException(
        StorageErrorCode.permissionDenied,
        'USB OTG permission was denied.',
      );
    }
    return bridge.mountUsbDevice(
      deviceId,
      forceReadWriteNtfs: forceReadWriteNtfs,
    );
  }

  Future<void> ejectVolume(StorageVolumeInfo volume) {
    return providerFor(volume).ejectVolume(volume);
  }

  Future<StorageVolumeInfo?> linkSafDirectory({String? initialUri}) {
    onSystemPromptLaunched?.call();
    return safProvider.linkNewDirectory(initialUri: initialUri);
  }

  Future<StorageVolumeInfo?> linkSafForOsVolume(StorageVolumeInfo volume) async {
    onSystemPromptLaunched?.call();
    final uri = await bridge.requestSafTreeForOsVolume(volume.id);
    if (uri == null || uri.isEmpty) return null;
    return safProvider.registerPersistedTreeUri(
      uri,
      label: volume.label,
      filesystemFormat: volume.filesystemFormat,
      isUsb: volume.isUsb,
      isSdCard: volume.isSdCard,
    );
  }

  Future<void> openExternal(FileEntry entry) {
    onSystemPromptLaunched?.call();
    return bridge.openExternalFile(
      volumeId: entry.volumeId,
      path: entry.path,
      externalUri: entry.externalUri,
      mimeType: entry.mimeType,
    );
  }

  Future<void> shareEntries(List<FileEntry> entries) {
    onSystemPromptLaunched?.call();
    return bridge.shareFiles(entries);
  }

  void _ensureWriteAllowed(StorageVolumeInfo volume) {
    if (volume.isReadOnly) {
      throw StorageException(
        StorageErrorCode.readOnlyFilesystem,
        volume.statusMessage ??
            '${volume.label} (${volume.filesystemFormat}) is mounted read-only.',
      );
    }
  }
}
