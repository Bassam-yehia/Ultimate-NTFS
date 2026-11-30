import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nova_files/src/core/errors/storage_exception.dart';
import 'package:nova_files/src/core/utils/formatters.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/domain/file_entry.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/services/favorites_recent_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('Formatters', () {
    test('formats byte sizes and unavailable values honestly', () {
      expect(Formatters.formatBytes(null), 'Unavailable');
      expect(Formatters.formatBytes(-1), 'Unavailable');
      expect(Formatters.formatBytes(512), '512 B');
      expect(Formatters.formatBytes(1024), '1.00 KB');
      expect(Formatters.formatBytes(5 * 1024 * 1024), '5.00 MB');
      expect(Formatters.formatBytes(2 * 1024 * 1024 * 1024), '2.00 GB');
    });

    test('normalizes virtual paths cleanly', () {
      expect(Formatters.joinPath('/', 'Docs'), '/Docs');
      expect(Formatters.joinPath('/Docs/', 'a.txt'), '/Docs/a.txt');
      expect(Formatters.parentPath('/Docs/a.txt'), '/Docs');
      expect(Formatters.parentPath('/Docs'), '/');
      expect(Formatters.baseName('/Docs/a.txt'), 'a.txt');
    });
  });

  group('StorageVolumeInfo', () {
    test('computes usedBytes, usedRatio, and readOnly state accurately', () {
      const vol = StorageVolumeInfo(
        id: 'usb_1',
        label: 'NTFS Drive',
        providerKind: StorageProviderKind.usbNtfs,
        filesystemFormat: 'NTFS',
        rootPath: '/',
        totalBytes: 1000,
        freeBytes: 250,
      );
      expect(vol.hasVerifiedCapacity, isTrue);
      expect(vol.usedBytes, 750);
      expect(vol.usedRatio, closeTo(0.75, 0.001));
      expect(vol.isReadOnly, isFalse);

      const unknownVol = StorageVolumeInfo(
        id: 'saf_1',
        label: 'SAF',
        providerKind: StorageProviderKind.saf,
        filesystemFormat: 'SAF',
        rootPath: 'content://tree',
      );
      expect(unknownVol.hasVerifiedCapacity, isFalse);
      expect(unknownVol.usedBytes, isNull);
    });
  });

  group('UserStoragePreferences', () {
    test('persists favorites, recent entries, hidden toggle, and theme mode', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = UserStoragePreferences();
      await prefs.load();

      const file = FileEntry(
        id: '1',
        volumeId: 'internal',
        path: '/Docs/spec.md',
        name: 'spec.md',
        isDirectory: false,
        sizeBytes: 120,
      );

      await prefs.toggleFavorite(file);
      expect(prefs.isFavorite('internal', '/Docs/spec.md'), isTrue);

      await prefs.recordRecentAccess(file);
      expect(prefs.recentEntries.length, 1);

      await prefs.setShowHiddenFiles(true);
      await prefs.setLargeFileThresholdMb(100);
      await prefs.setThemeModeName('dark');

      final reloaded = UserStoragePreferences();
      await reloaded.load();
      expect(reloaded.isFavorite('internal', '/Docs/spec.md'), isTrue);
      expect(reloaded.recentEntries.first.name, 'spec.md');
      expect(reloaded.showHiddenFiles, isTrue);
      expect(reloaded.largeFileThresholdMb, 100);
      expect(reloaded.themeModeName, 'dark');
    });
  });

  group('NtfsHealthState & Status Labels', () {
    test('maps every NTFS health state to the exact status label', () {
      const rw = StorageVolumeInfo(
        id: 'usb_1',
        label: 'USB',
        providerKind: StorageProviderKind.usbNtfs,
        filesystemFormat: 'NTFS',
        rootPath: '/',
        healthState: NtfsHealthState.healthy,
      );
      expect(rw.ntfsStatusLabel, 'NTFS — Read & Write');

      const ro = StorageVolumeInfo(
        id: 'usb_2',
        label: 'USB',
        providerKind: StorageProviderKind.usbNtfs,
        filesystemFormat: 'NTFS',
        rootPath: '/',
        status: VolumeConnectionStatus.readOnly,
        healthState: NtfsHealthState.healthy,
        capabilities: StorageCapabilities.readOnly(),
      );
      expect(ro.ntfsStatusLabel, 'NTFS — Read Only');

      const checking = StorageVolumeInfo(
        id: 'usb_3',
        label: 'USB',
        providerKind: StorageProviderKind.usbNtfs,
        filesystemFormat: 'NTFS',
        rootPath: '/',
        healthState: NtfsHealthState.checking,
      );
      expect(checking.ntfsStatusLabel, 'NTFS — Checking');

      for (final state in [
        NtfsHealthState.dirtyVolume,
        NtfsHealthState.dirtyLogFile,
        NtfsHealthState.windowsFastStartupOrCache,
      ]) {
        final vol = StorageVolumeInfo(
          id: 'usb_${state.name}',
          label: 'USB',
          providerKind: StorageProviderKind.usbNtfs,
          filesystemFormat: 'NTFS',
          rootPath: '/',
          status: VolumeConnectionStatus.readOnly,
          healthState: state,
          capabilities: const StorageCapabilities.readOnly(),
        );
        expect(vol.ntfsStatusLabel, 'NTFS — Recoverable Error');
      }

      for (final state in [
        NtfsHealthState.corrupt,
        NtfsHealthState.unsupported,
      ]) {
        final vol = StorageVolumeInfo(
          id: 'usb_${state.name}',
          label: 'USB',
          providerKind: StorageProviderKind.usbNtfs,
          filesystemFormat: 'NTFS',
          rootPath: '/',
          status: VolumeConnectionStatus.unsupported,
          healthState: state,
          capabilities: const StorageCapabilities.readOnly(),
        );
        expect(vol.ntfsStatusLabel, 'NTFS — Unsupported State');
      }
    });
  });

  group('NativeStorageBridge health & error mapping', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('com.novafiles.nova_files/storage');

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('parses healthState and diagnosticDetail and maps eject/corrupt errors', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        switch (call.method) {
          case 'getStorageOverview':
            return <String, dynamic>{
              'permissions': <String, dynamic>{
                'hasAllFilesAccess': true,
                'hasMediaAccess': true,
                'supportsUsbHost': true,
                'androidSdkInt': 34,
              },
              'volumes': [
                <String, dynamic>{
                  'id': 'usb_99',
                  'label': 'Win11USB',
                  'providerKind': 'usbNtfs',
                  'filesystemFormat': 'NTFS',
                  'rootPath': '/',
                  'totalBytes': 1000000,
                  'freeBytes': 500000,
                  'isRemovable': true,
                  'isUsb': true,
                  'status': 'readOnly',
                  'healthState': 'windowsFastStartupOrCache',
                  'diagnosticDetail': 'Windows \$LogFile v2.0 metadata cache is uncheckpointed',
                  'capabilities': <String, dynamic>{
                    'canRead': true,
                    'canWrite': false,
                    'canCopy': true,
                  },
                },
              ],
              'usbDevices': const <Map<String, dynamic>>[],
            };
          case 'ejectUsbDevice':
            throw PlatformException(
              code: 'TRANSFER_IN_PROGRESS',
              message: 'Cannot eject while writes are running',
            );
          case 'mountUsbDevice':
            throw PlatformException(
              code: 'CORRUPT_NTFS',
              message: 'Run chkdsk X: /f on Windows',
            );
          default:
            return null;
        }
      });

      final bridge = NativeStorageBridge();
      final snapshot = await bridge.getStorageOverview();
      expect(snapshot.volumes.length, 1);
      final vol = snapshot.volumes.first;
      expect(vol.healthState, NtfsHealthState.windowsFastStartupOrCache);
      expect(vol.ntfsStatusLabel, 'NTFS — Recoverable Error');
      expect(vol.diagnosticDetail, contains('uncheckpointed'));
      expect(vol.isReadOnly, isTrue);

      await expectLater(
        bridge.ejectUsbDevice(99),
        throwsA(
          isA<StorageException>().having(
            (e) => e.code,
            'code',
            StorageErrorCode.transferInProgress,
          ),
        ),
      );

      await expectLater(
        bridge.mountUsbDevice(99),
        throwsA(
          isA<StorageException>().having(
            (e) => e.code,
            'code',
            StorageErrorCode.corruptFilesystem,
          ),
        ),
      );
    });
  });
}
