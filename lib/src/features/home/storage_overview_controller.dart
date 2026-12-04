import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/errors/storage_exception.dart';
import '../../storage/data/native_storage_bridge.dart';
import '../../storage/domain/file_entry.dart';
import '../../storage/domain/storage_volume.dart';
import '../../storage/services/storage_repository.dart';

/// Holds storage volumes, attached USB OTG hardware, permissions, and category summaries.
class StorageOverviewController extends ChangeNotifier {
  final StorageRepository _repository;
  StreamSubscription<UsbHardwareEvent>? _hardwareSub;

  bool _isLoading = false;
  String? _errorMessage;
  NativePermissionStatus _permissions = const NativePermissionStatus(
    hasAllFilesAccess: false,
    hasMediaAccess: false,
    supportsUsbHost: false,
    androidSdkInt: 0,
  );
  List<StorageVolumeInfo> _volumes = const [];
  List<AttachedUsbHardware> _usbDevices = const [];
  final Map<int, String> _usbWarnings = {};
  final Set<int> _mountingDeviceIds = {};
  final Set<int> _ejectingDeviceIds = {};
  Future<void>? _inFlightRefresh;
  DateTime? _lastRefreshAt;

  StorageOverviewController(this._repository) {
    _hardwareSub = _repository.hardwareEvents().listen((event) {
      if (event.type == 'detached' && event.deviceId != null) {
        _usbWarnings.remove(event.deviceId);
      }
      unawaited(refresh(silent: _volumes.isNotEmpty));
    });
  }

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  NativePermissionStatus get permissions => _permissions;
  List<StorageVolumeInfo> get volumes => _volumes;
  List<AttachedUsbHardware> get usbDevices => _usbDevices;

  bool isMountingDevice(int deviceId) => _mountingDeviceIds.contains(deviceId);
  bool isEjectingDevice(int? deviceId) =>
      deviceId != null && _ejectingDeviceIds.contains(deviceId);

  List<AttachedUsbHardware> get unmountedUsbDevices {
    final mountedDeviceIds = _volumes
        .where((v) => v.usbDeviceId != null)
        .map((v) => v.usbDeviceId!)
        .toSet();
    return _usbDevices
        .where((d) => !d.isMountedByOs && !mountedDeviceIds.contains(d.deviceId))
        .toList();
  }

  String? warningForUsbDevice(int deviceId) => _usbWarnings[deviceId];

  StorageVolumeInfo? volumeById(String volumeId) {
    for (final v in _volumes) {
      if (v.id == volumeId) return v;
    }
    return null;
  }

  Future<void> refresh({bool silent = false}) {
    final inFlight = _inFlightRefresh;
    if (inFlight != null) return inFlight;

    final future = _runRefresh(silent: silent);
    _inFlightRefresh = future;
    future.whenComplete(() {
      if (identical(_inFlightRefresh, future)) {
        _inFlightRefresh = null;
      }
    });
    return future;
  }

  Future<void> refreshOnResume() async {
    final last = _lastRefreshAt;
    if (last != null &&
        DateTime.now().difference(last) < const Duration(milliseconds: 1500)) {
      return;
    }
    await refresh(silent: _volumes.isNotEmpty);
  }

  Future<void> _runRefresh({required bool silent}) async {
    final showSpinner = !silent || _volumes.isEmpty;
    if (showSpinner) {
      _isLoading = true;
      _errorMessage = null;
      notifyListeners();
    } else {
      _errorMessage = null;
    }
    try {
      final overview = await _repository.loadOverview();
      _permissions = overview.permissions;
      _volumes = overview.volumes;
      _usbDevices = overview.usbDevices;
      _lastRefreshAt = DateTime.now();
    } catch (e) {
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> requestAllFilesAccess() async {
    _repository.onSystemPromptLaunched?.call();
    await _repository.bridge.requestManageAllFilesPermission();
    await refresh();
  }

  Future<void> requestMediaPermissions() async {
    _repository.onSystemPromptLaunched?.call();
    await _repository.bridge.requestMediaPermissions();
    await refresh();
  }

  Future<List<StorageVolumeInfo>> mountUsbDevice(
    int deviceId, {
    bool forceReadWriteNtfs = false,
  }) async {
    _usbWarnings.remove(deviceId);
    _mountingDeviceIds.add(deviceId);
    notifyListeners();
    try {
      final mounted = await _repository.mountUsbDevice(
        deviceId,
        forceReadWriteNtfs: forceReadWriteNtfs,
      );
      await refresh(silent: true);
      return mounted;
    } on StorageException catch (e) {
      _usbWarnings[deviceId] = e.message;
      notifyListeners();
      rethrow;
    } finally {
      _mountingDeviceIds.remove(deviceId);
      notifyListeners();
    }
  }

  Future<void> ejectVolume(StorageVolumeInfo volume) async {
    final devId = volume.usbDeviceId;
    if (devId != null) {
      if (_ejectingDeviceIds.contains(devId)) return;
      _ejectingDeviceIds.add(devId);
      notifyListeners();
    }
    try {
      await _repository.ejectVolume(volume);
      await refresh(silent: true);
    } finally {
      if (devId != null) {
        _ejectingDeviceIds.remove(devId);
        notifyListeners();
      }
    }
  }

  Future<StorageVolumeInfo?> linkSafDirectory() async {
    final linked = await _repository.linkSafDirectory();
    if (linked != null) {
      await refresh();
    }
    return linked;
  }

  Future<StorageVolumeInfo?> linkSafForOsVolume(StorageVolumeInfo volume) async {
    final linked = await _repository.linkSafForOsVolume(volume);
    if (linked != null) {
      await refresh();
    }
    return linked;
  }

  Future<void> unlinkSafVolume(StorageVolumeInfo volume) async {
    await _repository.safProvider.unlinkGrant(volume.id);
    await refresh();
  }

  Future<List<FileEntry>> loadCategoryEntries(
    FileCategory category, {
    int largeFileMinBytes = 50 * 1024 * 1024,
    bool largeFilesOnly = false,
  }) {
    return _repository.queryCategory(
      category,
      largeFileMinBytes: largeFileMinBytes,
      largeFilesOnly: largeFilesOnly,
    );
  }

  @override
  void dispose() {
    unawaited(_hardwareSub?.cancel());
    super.dispose();
  }
}
