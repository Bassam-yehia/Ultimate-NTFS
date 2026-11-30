import 'package:flutter/foundation.dart';

/// Identifies which storage backend manages a given volume.
enum StorageProviderKind {
  internal,
  saf,
  usbFat32,
  usbNtfs,
  usbExfat,
  unknown,
}

enum VolumeConnectionStatus {
  mounted,
  requiresPermission,
  readOnly,
  unsupported,
  disconnected,
}

/// Granular NTFS mount and filesystem health state reported by the native driver.
enum NtfsHealthState {
  healthy,
  checking,
  dirtyVolume,
  dirtyLogFile,
  windowsFastStartupOrCache,
  corrupt,
  unsupported,
}

@immutable
class StorageCapabilities {
  final bool canRead;
  final bool canWrite;
  final bool canCreateFolder;
  final bool canCreateFile;
  final bool canRename;
  final bool canMove;
  final bool canCopy;
  final bool canDelete;
  final bool canStreamRandomAccess;

  /// Null means unlimited by filesystem specification; FAT32 is 4294967295 (4 GiB - 1).
  final int? maxFileSizeBytes;

  const StorageCapabilities({
    this.canRead = true,
    this.canWrite = true,
    this.canCreateFolder = true,
    this.canCreateFile = true,
    this.canRename = true,
    this.canMove = true,
    this.canCopy = true,
    this.canDelete = true,
    this.canStreamRandomAccess = true,
    this.maxFileSizeBytes,
  });

  const StorageCapabilities.readOnly()
      : canRead = true,
        canWrite = false,
        canCreateFolder = false,
        canCreateFile = false,
        canRename = false,
        canMove = false,
        canCopy = true,
        canDelete = false,
        canStreamRandomAccess = true,
        maxFileSizeBytes = null;

  factory StorageCapabilities.fromJson(Map<String, dynamic> json) {
    return StorageCapabilities(
      canRead: json['canRead'] as bool? ?? true,
      canWrite: json['canWrite'] as bool? ?? false,
      canCreateFolder: json['canCreateFolder'] as bool? ?? false,
      canCreateFile: json['canCreateFile'] as bool? ?? false,
      canRename: json['canRename'] as bool? ?? false,
      canMove: json['canMove'] as bool? ?? false,
      canCopy: json['canCopy'] as bool? ?? true,
      canDelete: json['canDelete'] as bool? ?? false,
      canStreamRandomAccess: json['canStreamRandomAccess'] as bool? ?? false,
      maxFileSizeBytes: (json['maxFileSizeBytes'] as num?)?.toInt(),
    );
  }
}

@immutable
class StorageVolumeInfo {
  final String id;
  final String label;
  final StorageProviderKind providerKind;

  /// Human-readable filesystem label, e.g., "FAT32", "NTFS", "exFAT", "Internal".
  final String filesystemFormat;
  final String rootPath;
  final int? totalBytes;
  final int? freeBytes;
  final bool isRemovable;
  final bool isUsb;
  final bool isSdCard;
  final VolumeConnectionStatus status;
  final NtfsHealthState healthState;
  final String? statusMessage;
  final String? diagnosticDetail;
  final StorageCapabilities capabilities;

  /// Optional USB metadata for native OTG volumes.
  final int? usbDeviceId;
  final int? partitionIndex;

  const StorageVolumeInfo({
    required this.id,
    required this.label,
    required this.providerKind,
    required this.filesystemFormat,
    required this.rootPath,
    this.totalBytes,
    this.freeBytes,
    this.isRemovable = false,
    this.isUsb = false,
    this.isSdCard = false,
    this.status = VolumeConnectionStatus.mounted,
    this.healthState = NtfsHealthState.healthy,
    this.statusMessage,
    this.diagnosticDetail,
    this.capabilities = const StorageCapabilities(),
    this.usbDeviceId,
    this.partitionIndex,
  });

  bool get isNtfs =>
      providerKind == StorageProviderKind.usbNtfs ||
      filesystemFormat.toUpperCase() == 'NTFS';

  String get ntfsStatusLabel {
    if (healthState == NtfsHealthState.checking) return 'NTFS — Checking';
    if (healthState == NtfsHealthState.corrupt ||
        healthState == NtfsHealthState.unsupported ||
        status == VolumeConnectionStatus.unsupported) {
      return 'NTFS — Unsupported State';
    }
    if (healthState == NtfsHealthState.dirtyVolume ||
        healthState == NtfsHealthState.dirtyLogFile ||
        healthState == NtfsHealthState.windowsFastStartupOrCache) {
      return 'NTFS — Recoverable Error';
    }
    if (isReadOnly) return 'NTFS — Read Only';
    return 'NTFS — Read & Write';
  }

  int? get usedBytes {
    if (totalBytes == null || freeBytes == null) return null;
    final used = totalBytes! - freeBytes!;
    return used < 0 ? 0 : used;
  }

  double? get usedRatio {
    final total = totalBytes;
    final used = usedBytes;
    if (total == null || used == null || total <= 0) return null;
    return (used / total).clamp(0.0, 1.0);
  }

  bool get hasVerifiedCapacity =>
      totalBytes != null && freeBytes != null && totalBytes! > 0;

  bool get isReadOnly =>
      !capabilities.canWrite || status == VolumeConnectionStatus.readOnly;

  StorageVolumeInfo copyWith({
    String? label,
    StorageProviderKind? providerKind,
    String? filesystemFormat,
    String? rootPath,
    int? totalBytes,
    int? freeBytes,
    VolumeConnectionStatus? status,
    NtfsHealthState? healthState,
    String? statusMessage,
    String? diagnosticDetail,
    StorageCapabilities? capabilities,
  }) {
    return StorageVolumeInfo(
      id: id,
      label: label ?? this.label,
      providerKind: providerKind ?? this.providerKind,
      filesystemFormat: filesystemFormat ?? this.filesystemFormat,
      rootPath: rootPath ?? this.rootPath,
      totalBytes: totalBytes ?? this.totalBytes,
      freeBytes: freeBytes ?? this.freeBytes,
      isRemovable: isRemovable,
      isUsb: isUsb,
      isSdCard: isSdCard,
      status: status ?? this.status,
      healthState: healthState ?? this.healthState,
      statusMessage: statusMessage ?? this.statusMessage,
      diagnosticDetail: diagnosticDetail ?? this.diagnosticDetail,
      capabilities: capabilities ?? this.capabilities,
      usbDeviceId: usbDeviceId,
      partitionIndex: partitionIndex,
    );
  }
}
