import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/src/app.dart';
import 'package:nova_files/src/features/home/storage_overview_controller.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/file_entry.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/services/favorites_recent_service.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

class MockBridge extends Mock implements NativeStorageBridge {}

class MockSafProvider extends Mock implements SafStorageProvider {}

void main() {
  late Directory tempDir;
  late MockBridge bridge;
  late MockSafProvider saf;
  late StorageRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('novafiles_widget_test_');
    await File(p.join(tempDir.path, 'sample.txt')).writeAsString('Hello World');

    bridge = MockBridge();
    saf = MockSafProvider();

    when(() => bridge.hardwareEvents()).thenAnswer((_) => const Stream.empty());
    when(() => saf.listVolumes()).thenAnswer((_) async => const []);
    when(() => bridge.queryMediaCategory(
          FileCategory.recent,
          limit: any(named: 'limit'),
          largeFileMinBytes: any(named: 'largeFileMinBytes'),
          largeFilesOnly: any(named: 'largeFilesOnly'),
        )).thenAnswer((_) async => const []);
    when(() => bridge.getStorageOverview()).thenAnswer(
      (_) async => StorageOverviewSnapshot(
        permissions: const NativePermissionStatus(
          hasAllFilesAccess: true,
          hasMediaAccess: true,
          supportsUsbHost: true,
          androidSdkInt: 34,
        ),
        volumes: [
          StorageVolumeInfo(
            id: 'internal',
            label: 'Internal storage',
            providerKind: StorageProviderKind.internal,
            filesystemFormat: 'Internal',
            rootPath: tempDir.path,
            totalBytes: 128 * 1024 * 1024 * 1024,
            freeBytes: 64 * 1024 * 1024 * 1024,
          ),
          const StorageVolumeInfo(
            id: 'usb_ntfs_1',
            label: 'Sandisk NTFS',
            providerKind: StorageProviderKind.internal,
            filesystemFormat: 'NTFS',
            rootPath: '/mnt/fake',
            totalBytes: 64 * 1024 * 1024 * 1024,
            freeBytes: 32 * 1024 * 1024 * 1024,
            isRemovable: true,
            isUsb: true,
            usbDeviceId: 1001,
          ),
        ],
        usbDevices: const [
          AttachedUsbHardware(
            deviceId: 2002,
            productName: 'Kingston DataTraveler',
            manufacturerName: 'Kingston',
            vendorId: 1,
            productId: 2,
            hasPermission: false,
            isMassStorage: true,
            isMountedByOs: false,
          ),
        ],
      ),
    );

    repo = StorageRepository(
      bridge: bridge,
      safProvider: saf,
      providers: [InternalStorageProvider()],
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      for (int attempt = 0; attempt < 5; attempt++) {
        try {
          await tempDir.delete(recursive: true);
          break;
        } on PathAccessException {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      }
    }
  });

  testWidgets('Home screen renders Samsung My Files sections and opens browser', (tester) async {
    final prefs = UserStoragePreferences();
    await tester.pumpWidget(
      NovaFilesApp(
        repositoryOverride: repo,
        preferencesOverride: prefs,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Ultimate NTFS'), findsWidgets);
    expect(find.text('Storage'), findsOneWidget);
    expect(find.text('Categories'), findsOneWidget);
    expect(find.text('Internal storage'), findsOneWidget);
    expect(find.text('Sandisk NTFS'), findsOneWidget);
    expect(find.text('NTFS'), findsOneWidget);
    expect(find.text('Kingston DataTraveler'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Quick access'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Quick access'), findsOneWidget);

    await tester.scrollUntilVisible(
      find.text('Internal storage'),
      -200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Internal storage'));
    await tester.pump(const Duration(milliseconds: 350));
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('sample.txt').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.text('sample.txt'), findsOneWidget);

    // Regression test: triggering a paste conflict inside MaterialApp.builder
    // must open the conflict dialog cleanly via navigatorKey without crashing
    // with "Navigator operation requested with a context that does not include a Navigator".
    await tester.longPress(find.text('sample.txt'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Paste here'));
    for (int i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text('File already exists').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.text('File already exists'), findsOneWidget);
    await tester.tap(find.text('Keep Both'));
    await tester.pumpAndSettle();
    for (int i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text('sample (1).txt').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('sample (1).txt'), findsOneWidget);

    // Open Settings and toggle dark theme cleanly.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dark'));
    await tester.pumpAndSettle();
  });

  test('StorageOverviewController coalesces refreshes and skips immediate resume rescan', () async {
    final controller = StorageOverviewController(repo);
    await Future.wait([
      controller.refresh(),
      controller.refresh(silent: true),
    ]);

    verify(() => bridge.getStorageOverview()).called(1);
    expect(controller.volumes.length, 2);

    // Immediate resume within cooldown must not trigger a second storage scan.
    await controller.refreshOnResume();
    verifyNever(() => bridge.getStorageOverview());
    controller.dispose();
  });
}
