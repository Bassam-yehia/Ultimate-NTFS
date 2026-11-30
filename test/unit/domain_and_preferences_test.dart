import 'package:flutter_test/flutter_test.dart';
import 'package:nova_files/src/core/utils/formatters.dart';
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
}
