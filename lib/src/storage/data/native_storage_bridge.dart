import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../core/errors/storage_exception.dart';
import '../domain/file_entry.dart';
import '../domain/storage_volume.dart';

@immutable
class NativePermissionStatus {
  final bool hasAllFilesAccess;
  final bool hasMediaAccess;
  final bool supportsUsbHost;
  final int androidSdkInt;

  const NativePermissionStatus({
    required this.hasAllFilesAccess,
    required this.hasMediaAccess,
    required this.supportsUsbHost,
    required this.androidSdkInt,
  });

  factory NativePermissionStatus.fromJson(Map<String, dynamic> json) {
    return NativePermissionStatus(
      hasAllFilesAccess: json['hasAllFilesAccess'] as bool? ?? false,
      hasMediaAccess: json['hasMediaAccess'] as bool? ?? false,
      supportsUsbHost: json['supportsUsbHost'] as bool? ?? false,
      androidSdkInt: (json['androidSdkInt'] as num?)?.toInt() ?? 0,
    );
  }
}

@immutable
class AttachedUsbHardware {
  final int deviceId;
  final String productName;
  final String manufacturerName;
  final int vendorId;
  final int productId;
  final bool hasPermission;
  final bool isMassStorage;
  final bool isMountedByOs;
  final bool hasUaspOnlyInterface;

  const AttachedUsbHardware({
    required this.deviceId,
    required this.productName,
    required this.manufacturerName,
    required this.vendorId,
    required this.productId,
    required this.hasPermission,
    required this.isMassStorage,
    required this.isMountedByOs,
    this.hasUaspOnlyInterface = false,
  });

  factory AttachedUsbHardware.fromJson(Map<String, dynamic> json) {
    return AttachedUsbHardware(
      deviceId: (json['deviceId'] as num).toInt(),
      productName: json['productName'] as String? ?? 'USB Storage Device',
      manufacturerName: json['manufacturerName'] as String? ?? '',
      vendorId: (json['vendorId'] as num?)?.toInt() ?? 0,
      productId: (json['productId'] as num?)?.toInt() ?? 0,
      hasPermission: json['hasPermission'] as bool? ?? false,
      isMassStorage: json['isMassStorage'] as bool? ?? false,
      isMountedByOs: json['isMountedByOs'] as bool? ?? false,
      hasUaspOnlyInterface: json['hasUaspOnlyInterface'] as bool? ?? false,
    );
  }
}

@immutable
class StorageOverviewSnapshot {
  final NativePermissionStatus permissions;
  final List<StorageVolumeInfo> volumes;
  final List<AttachedUsbHardware> usbDevices;

  const StorageOverviewSnapshot({
    required this.permissions,
    required this.volumes,
    required this.usbDevices,
  });
}

@immutable
class UsbHardwareEvent {
  final String type;
  final int? deviceId;
  final bool? granted;

  const UsbHardwareEvent({
    required this.type,
    this.deviceId,
    this.granted,
  });
}

/// Platform bridge abstracting Kotlin USB Host, `libaums`, `libntfs-3g`, `StatFs`, and `MediaStore`.
class NativeStorageBridge {
  static const MethodChannel _defaultChannel = MethodChannel(
    'com.novafiles.nova_files/storage',
  );
  static const EventChannel _defaultEvents = EventChannel(
    'com.novafiles.nova_files/storage_events',
  );

  final MethodChannel _channel;
  final EventChannel _events;

  NativeStorageBridge({
    MethodChannel? channel,
    EventChannel? events,
  })  : _channel = channel ?? _defaultChannel,
        _events = events ?? _defaultEvents;

  Stream<UsbHardwareEvent> hardwareEvents() {
    return _events.receiveBroadcastStream().map((dynamic raw) {
      if (raw is Map) {
        final map = Map<String, dynamic>.from(raw);
        return UsbHardwareEvent(
          type: map['type'] as String? ?? 'unknown',
          deviceId: (map['deviceId'] as num?)?.toInt(),
          granted: map['granted'] as bool?,
        );
      }
      return const UsbHardwareEvent(type: 'unknown');
    }).handleError((Object _) {
      // Ignore event channel errors on headless host tests.
    });
  }

  Future<StorageOverviewSnapshot> getStorageOverview() async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'getStorageOverview',
      );
      if (raw == null) {
        return const StorageOverviewSnapshot(
          permissions: NativePermissionStatus(
            hasAllFilesAccess: false,
            hasMediaAccess: false,
            supportsUsbHost: false,
            androidSdkInt: 0,
          ),
          volumes: [],
          usbDevices: [],
        );
      }
      final permMap = Map<String, dynamic>.from(
        (raw['permissions'] as Map?) ?? const <String, dynamic>{},
      );
      final rawVolumes = (raw['volumes'] as List?) ?? const [];
      final rawUsb = (raw['usbDevices'] as List?) ?? const [];

      return StorageOverviewSnapshot(
        permissions: NativePermissionStatus.fromJson(permMap),
        volumes: rawVolumes
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => _parseVolume(Map<String, dynamic>.from(e)))
            .toList(),
        usbDevices: rawUsb
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => AttachedUsbHardware.fromJson(Map<String, dynamic>.from(e)))
            .toList(),
      );
    } on MissingPluginException {
      return const StorageOverviewSnapshot(
        permissions: NativePermissionStatus(
          hasAllFilesAccess: false,
          hasMediaAccess: false,
          supportsUsbHost: false,
          androidSdkInt: 0,
        ),
        volumes: [],
        usbDevices: [],
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<bool> requestManageAllFilesPermission() async {
    return _invokeBool('requestManageAllFilesPermission');
  }

  Future<bool> requestMediaPermissions() async {
    return _invokeBool('requestMediaPermissions');
  }

  Future<String?> requestSafTreeForOsVolume(String volumeId) async {
    try {
      return await _channel.invokeMethod<String>(
        'requestSafTreeForOsVolume',
        <String, dynamic>{'volumeId': volumeId},
      );
    } on MissingPluginException {
      return null;
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<bool> requestUsbPermission(int deviceId) async {
    return _invokeBool('requestUsbPermission', {'deviceId': deviceId});
  }

  Future<List<StorageVolumeInfo>> mountUsbDevice(
    int deviceId, {
    bool forceReadWriteNtfs = false,
  }) async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>(
        'mountUsbDevice',
        <String, dynamic>{
          'deviceId': deviceId,
          'forceReadWriteNtfs': forceReadWriteNtfs,
        },
      );
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => _parseVolume(Map<String, dynamic>.from(e)))
          .toList();
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> ejectUsbDevice(int deviceId) async {
    try {
      await _channel.invokeMethod<void>(
        'ejectUsbDevice',
        <String, dynamic>{'deviceId': deviceId},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<List<FileEntry>> listUsbDirectory(
    String volumeId,
    String path, {
    bool includeHidden = false,
  }) async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>(
        'listUsbDirectory',
        <String, dynamic>{
          'volumeId': volumeId,
          'path': path,
          'includeHidden': includeHidden,
        },
      );
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map(
            (e) => FileEntry.fromJson(
              Map<String, dynamic>.from(e),
              volumeId: volumeId,
            ),
          )
          .toList();
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<FileEntry?> statUsbEntry(String volumeId, String path) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'statUsbEntry',
        <String, dynamic>{'volumeId': volumeId, 'path': path},
      );
      if (raw == null) return null;
      return FileEntry.fromJson(raw, volumeId: volumeId);
    } on PlatformException catch (e) {
      if (e.code == 'NOT_FOUND') return null;
      throw _mapPlatformException(e);
    }
  }

  Future<FileEntry> createUsbDirectory(
    String volumeId,
    String parentPath,
    String name,
  ) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'createUsbDirectory',
        <String, dynamic>{
          'volumeId': volumeId,
          'parentPath': parentPath,
          'name': name,
        },
      );
      if (raw == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Empty response creating USB directory.',
        );
      }
      return FileEntry.fromJson(raw, volumeId: volumeId);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<FileEntry> createUsbFile(
    String volumeId,
    String parentPath,
    String name,
  ) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'createUsbFile',
        <String, dynamic>{
          'volumeId': volumeId,
          'parentPath': parentPath,
          'name': name,
        },
      );
      if (raw == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Empty response creating USB file.',
        );
      }
      return FileEntry.fromJson(raw, volumeId: volumeId);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<FileEntry> renameUsbEntry(
    String volumeId,
    String path,
    String newName,
  ) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'renameUsbEntry',
        <String, dynamic>{
          'volumeId': volumeId,
          'path': path,
          'newName': newName,
        },
      );
      if (raw == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Empty response renaming USB entry.',
        );
      }
      return FileEntry.fromJson(raw, volumeId: volumeId);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> deleteUsbEntry(
    String volumeId,
    String path, {
    bool recursive = true,
  }) async {
    try {
      await _channel.invokeMethod<void>(
        'deleteUsbEntry',
        <String, dynamic>{
          'volumeId': volumeId,
          'path': path,
          'recursive': recursive,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<FileEntry> moveUsbEntry(
    String volumeId,
    String sourcePath,
    String targetParentPath,
    String newName,
  ) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'moveUsbEntry',
        <String, dynamic>{
          'volumeId': volumeId,
          'sourcePath': sourcePath,
          'targetParentPath': targetParentPath,
          'newName': newName,
        },
      );
      if (raw == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Empty response moving USB entry.',
        );
      }
      return FileEntry.fromJson(raw, volumeId: volumeId);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<Uint8List> readUsbFileChunk(
    String volumeId,
    String path, {
    required int offset,
    required int length,
  }) async {
    try {
      final bytes = await _channel.invokeMethod<Uint8List>(
        'readUsbFileChunk',
        <String, dynamic>{
          'volumeId': volumeId,
          'path': path,
          'offset': offset,
          'length': length,
        },
      );
      return bytes ?? Uint8List(0);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<String> openUsbWriteSession(
    String volumeId,
    String parentPath,
    String fileName, {
    bool overwrite = false,
  }) async {
    try {
      final sessionId = await _channel.invokeMethod<String>(
        'openUsbWriteSession',
        <String, dynamic>{
          'volumeId': volumeId,
          'parentPath': parentPath,
          'fileName': fileName,
          'overwrite': overwrite,
        },
      );
      if (sessionId == null || sessionId.isEmpty) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'Failed to initialize USB write session.',
        );
      }
      return sessionId;
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> writeUsbChunk(String sessionId, Uint8List bytes) async {
    try {
      await _channel.invokeMethod<void>(
        'writeUsbChunk',
        <String, dynamic>{'sessionId': sessionId, 'bytes': bytes},
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<FileEntry> commitUsbWriteSession(
    String volumeId,
    String sessionId, {
    int? modifiedMs,
  }) async {
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>(
        'commitUsbWriteSession',
        <String, dynamic>{
          'sessionId': sessionId,
          if (modifiedMs != null && modifiedMs > 0) 'modifiedMs': modifiedMs,
        },
      );
      if (raw == null) {
        throw const StorageException(
          StorageErrorCode.ioError,
          'USB write commit returned no metadata.',
        );
      }
      return FileEntry.fromJson(raw, volumeId: volumeId);
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> abortUsbWriteSession(String sessionId) async {
    try {
      await _channel.invokeMethod<void>(
        'abortUsbWriteSession',
        <String, dynamic>{'sessionId': sessionId},
      );
    } catch (_) {
      // Best-effort cleanup on cancellation/disconnect.
    }
  }

  Future<void> setUsbModifiedTime(
    String volumeId,
    String path,
    int modifiedMs,
  ) async {
    if (modifiedMs <= 0) return;
    try {
      await _channel.invokeMethod<void>(
        'setUsbModifiedTime',
        <String, dynamic>{
          'volumeId': volumeId,
          'path': path,
          'modifiedMs': modifiedMs,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<List<FileEntry>> queryMediaCategory(
    FileCategory category, {
    int limit = 250,
    int largeFileMinBytes = 50 * 1024 * 1024,
    bool largeFilesOnly = false,
  }) async {
    try {
      final raw = await _channel.invokeListMethod<dynamic>(
        'queryMediaCategory',
        <String, dynamic>{
          'category': category.name,
          'limit': limit,
          'largeFileMinBytes': largeFileMinBytes,
          'largeFilesOnly': largeFilesOnly,
        },
      );
      if (raw == null) return const [];
      return raw
          .whereType<Map<dynamic, dynamic>>()
          .map((e) {
            final map = Map<String, dynamic>.from(e);
            return FileEntry.fromJson(
              map,
              volumeId: map['volumeId'] as String? ?? 'internal',
            );
          })
          .toList();
    } on MissingPluginException {
      return const [];
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> openExternalFile({
    required String volumeId,
    required String path,
    String? externalUri,
    String? mimeType,
  }) async {
    try {
      await _channel.invokeMethod<void>(
        'openExternalFile',
        <String, dynamic>{
          'volumeId': volumeId,
          'path': path,
          'externalUri': externalUri,
          'mimeType': mimeType,
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<void> shareFiles(List<FileEntry> entries) async {
    try {
      await _channel.invokeMethod<void>(
        'shareFiles',
        <String, dynamic>{
          'items': entries
              .map(
                (e) => <String, dynamic>{
                  'volumeId': e.volumeId,
                  'path': e.path,
                  'name': e.name,
                  'externalUri': e.externalUri,
                  'mimeType': e.mimeType,
                },
              )
              .toList(),
        },
      );
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  Future<bool> _invokeBool(
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    try {
      return (await _channel.invokeMethod<bool>(method, arguments)) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException catch (e) {
      throw _mapPlatformException(e);
    }
  }

  StorageVolumeInfo _parseVolume(Map<String, dynamic> json) {
    final kindName = json['providerKind'] as String? ?? 'unknown';
    final kind = StorageProviderKind.values.firstWhere(
      (k) => k.name == kindName,
      orElse: () => StorageProviderKind.unknown,
    );
    final statusName = json['status'] as String? ?? 'mounted';
    final status = VolumeConnectionStatus.values.firstWhere(
      (s) => s.name == statusName,
      orElse: () => VolumeConnectionStatus.mounted,
    );
    final healthName = json['healthState'] as String?;
    final healthState = healthName != null
        ? NtfsHealthState.values.firstWhere(
            (h) => h.name == healthName,
            orElse: () => status == VolumeConnectionStatus.readOnly
                ? NtfsHealthState.dirtyVolume
                : NtfsHealthState.healthy,
          )
        : (status == VolumeConnectionStatus.readOnly
            ? NtfsHealthState.dirtyVolume
            : (status == VolumeConnectionStatus.unsupported
                ? NtfsHealthState.unsupported
                : NtfsHealthState.healthy));
    final capMap = json['capabilities'] is Map
        ? Map<String, dynamic>.from(json['capabilities'] as Map)
        : const <String, dynamic>{};

    return StorageVolumeInfo(
      id: json['id'] as String? ?? 'unknown',
      label: json['label'] as String? ?? 'Storage',
      providerKind: kind,
      filesystemFormat: json['filesystemFormat'] as String? ?? 'Unknown',
      rootPath: json['rootPath'] as String? ?? '/',
      totalBytes: (json['totalBytes'] as num?)?.toInt(),
      freeBytes: (json['freeBytes'] as num?)?.toInt(),
      isRemovable: json['isRemovable'] as bool? ?? false,
      isUsb: json['isUsb'] as bool? ?? false,
      isSdCard: json['isSdCard'] as bool? ?? false,
      status: status,
      healthState: healthState,
      statusMessage: json['statusMessage'] as String?,
      diagnosticDetail: json['diagnosticDetail'] as String?,
      capabilities: StorageCapabilities.fromJson(capMap),
      usbDeviceId: (json['usbDeviceId'] as num?)?.toInt(),
      partitionIndex: (json['partitionIndex'] as num?)?.toInt(),
    );
  }

  StorageException _mapPlatformException(PlatformException e) {
    final code = switch (e.code) {
      'PERMISSION_DENIED' => StorageErrorCode.permissionDenied,
      'NOT_FOUND' => StorageErrorCode.notFound,
      'ALREADY_EXISTS' => StorageErrorCode.alreadyExists,
      'INSUFFICIENT_SPACE' => StorageErrorCode.insufficientSpace,
      'FILE_TOO_LARGE' => StorageErrorCode.fileTooLargeForFilesystem,
      'READ_ONLY' => StorageErrorCode.readOnlyFilesystem,
      'DIRTY_NTFS' => StorageErrorCode.dirtyNtfsVolume,
      'CORRUPT_NTFS' => StorageErrorCode.corruptFilesystem,
      'TRANSFER_IN_PROGRESS' => StorageErrorCode.transferInProgress,
      'USB_EJECTING' => StorageErrorCode.transferInProgress,
      'EJECT_FAILED' => StorageErrorCode.ejectFailed,
      'USB_DISCONNECTED' => StorageErrorCode.usbDisconnected,
      'UNSUPPORTED_FS' => StorageErrorCode.unsupportedFilesystem,
      'UNSUPPORTED_TRANSPORT' => StorageErrorCode.unsupportedTransport,
      'INVALID_PATH' => StorageErrorCode.invalidPath,
      'CANCELLED' => StorageErrorCode.cancelled,
      _ => StorageErrorCode.ioError,
    };
    return StorageException(
      code,
      e.message ?? 'Native storage operation failed (${e.code}).',
      cause: e,
    );
  }
}
