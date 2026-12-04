import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/src/app.dart';
import 'package:nova_files/src/core/widgets/ntfs_health_sheet.dart';
import 'package:nova_files/src/features/browser/folder_browser_screen.dart';
import 'package:nova_files/src/features/home/storage_overview_controller.dart';
import 'package:nova_files/src/features/transfer/transfer_controller.dart';
import 'package:nova_files/src/features/transfer/transfer_overlay_widgets.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/native_usb_storage_provider.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/services/archive_service.dart';
import 'package:nova_files/src/storage/services/favorites_recent_service.dart';
import 'package:nova_files/src/storage/services/file_transfer_service.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class MockBridge extends Mock implements NativeStorageBridge {}

class MockSafProvider extends Mock implements SafStorageProvider {}

void main() {
  late Directory tempDir;
  late StorageVolumeInfo volume;
  late MockBridge bridge;
  late StorageRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('novafiles_browser_ui_');
    await File(p.join(tempDir.path, 'alpha.txt')).writeAsString('A');
    await File(p.join(tempDir.path, 'beta.txt')).writeAsString('B');

    volume = StorageVolumeInfo(
      id: 'internal',
      label: 'Internal',
      providerKind: StorageProviderKind.internal,
      filesystemFormat: 'Internal',
      rootPath: tempDir.path,
      totalBytes: 1024 * 1024,
      freeBytes: 512 * 1024,
    );

    bridge = MockBridge();
    final saf = MockSafProvider();
    when(() => bridge.hardwareEvents()).thenAnswer((_) => const Stream.empty());
    when(() => bridge.ejectUsbDevice(any())).thenAnswer((_) async {});
    when(() => saf.listVolumes()).thenAnswer((_) async => const []);
    when(() => bridge.getStorageOverview()).thenAnswer(
      (_) async => StorageOverviewSnapshot(
        permissions: const NativePermissionStatus(
          hasAllFilesAccess: true,
          hasMediaAccess: true,
          supportsUsbHost: true,
          androidSdkInt: 34,
        ),
        volumes: [volume],
        usbDevices: const [],
      ),
    );

    repo = StorageRepository(
      bridge: bridge,
      safProvider: saf,
      providers: [
        InternalStorageProvider(),
        NativeUsbStorageProvider(bridge),
      ],
    );
  });

  tearDown(() async {
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  testWidgets('FolderBrowserScreen creates folder, multi-selects, and confirms delete', (tester) async {
    final prefs = UserStoragePreferences();
    await prefs.load();
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController()),
          ChangeNotifierProvider.value(value: prefs),
          Provider.value(value: repo),
          ChangeNotifierProvider(create: (_) => StorageOverviewController(repo)),
          ChangeNotifierProvider(
            create: (_) => TransferController(
              transferService: FileTransferService(repo),
              archiveService: ArchiveService(repo),
            ),
          ),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) => TransferOverlayListener(
            navigatorKey: navigatorKey,
            child: child ?? const SizedBox.shrink(),
          ),
          home: FolderBrowserScreen(volume: volume),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('alpha.txt').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.text('alpha.txt'), findsOneWidget);
    expect(find.text('beta.txt'), findsOneWidget);

    // Create a new folder via FAB menu.
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('New folder'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'WorkDocs');
    await tester.pump();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    for (int i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text('WorkDocs').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.text('WorkDocs'), findsOneWidget);

    // Long-press alpha.txt to enter multi-select and delete with confirmation dialog.
    await tester.longPress(find.text('alpha.txt'));
    await tester.pumpAndSettle();
    expect(find.text('1 selected'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete permanently?'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    for (int i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text('alpha.txt').evaluate().isEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.text('alpha.txt'), findsNothing);
  });

  testWidgets('FolderBrowserScreen edits text file inline and saves changes to disk', (tester) async {
    final prefs = UserStoragePreferences();
    await prefs.load();
    final navigatorKey = GlobalKey<NavigatorState>();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController()),
          ChangeNotifierProvider.value(value: prefs),
          Provider.value(value: repo),
          ChangeNotifierProvider(create: (_) => StorageOverviewController(repo)),
          ChangeNotifierProvider(
            create: (_) => TransferController(
              transferService: FileTransferService(repo),
              archiveService: ArchiveService(repo),
            ),
          ),
        ],
        child: MaterialApp(
          navigatorKey: navigatorKey,
          builder: (context, child) => TransferOverlayListener(
            navigatorKey: navigatorKey,
            child: child ?? const SizedBox.shrink(),
          ),
          home: FolderBrowserScreen(volume: volume),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('alpha.txt').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    await tester.tap(find.text('alpha.txt'));
    await tester.pump();
    for (int i = 0; i < 30; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.text('Edit File').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.text('Edit File'), findsOneWidget);
    await tester.ensureVisible(find.text('Edit File'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit File'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).last, 'Edited on NTFS');
    await tester.pump();
    await tester.ensureVisible(find.text('Save to Drive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save to Drive'));
    await tester.pump();
    for (int i = 0; i < 40; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 25)));
      await tester.pump();
      if (find.textContaining('Saved alpha.txt').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();

    expect(find.textContaining('Saved alpha.txt'), findsOneWidget);
    final savedText = await tester.runAsync(
      () => File(p.join(tempDir.path, 'alpha.txt')).readAsString(),
    );
    expect(savedText, 'Edited on NTFS');
  });

  testWidgets('NTFS health sheet shows chkdsk/Fast Startup recovery and safe eject blocks active transfers', (tester) async {
    final prefs = UserStoragePreferences();
    await prefs.load();
    final overview = StorageOverviewController(repo);
    final transfer = TransferController(
      transferService: FileTransferService(repo),
      archiveService: ArchiveService(repo),
    );

    const dirtyNtfsVol = StorageVolumeInfo(
      id: 'usb_99',
      label: 'Win11Drive',
      providerKind: StorageProviderKind.usbNtfs,
      filesystemFormat: 'NTFS',
      rootPath: '/',
      totalBytes: 1024 * 1024 * 1024,
      freeBytes: 512 * 1024 * 1024,
      isRemovable: true,
      isUsb: true,
      usbDeviceId: 99,
      status: VolumeConnectionStatus.readOnly,
      healthState: NtfsHealthState.windowsFastStartupOrCache,
      diagnosticDetail: 'Windows \$LogFile v2.0 metadata cache is uncheckpointed',
      capabilities: StorageCapabilities.readOnly(),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeController()),
          ChangeNotifierProvider.value(value: prefs),
          Provider.value(value: repo),
          ChangeNotifierProvider.value(value: overview),
          ChangeNotifierProvider.value(value: transfer),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  ElevatedButton(
                    onPressed: () => showNtfsHealthAndRecoverySheet(
                      context: context,
                      volume: dirtyNtfsVol,
                    ),
                    child: const Text('Inspect'),
                  ),
                  ElevatedButton(
                    onPressed: () => confirmAndSafelyEjectUsb(
                      context: context,
                      volume: dirtyNtfsVol,
                      overview: overview,
                      transfer: transfer,
                    ),
                    child: const Text('Eject'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Inspect health & recovery guidance
    await tester.tap(find.text('Inspect'));
    await tester.pumpAndSettle();
    expect(find.text('NTFS — Recoverable Error'), findsOneWidget);
    expect(find.textContaining('chkdsk X: /f'), findsOneWidget);
    expect(find.textContaining('shutdown /s /f /t 0'), findsOneWidget);
    await tester.ensureVisible(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // 2. While active save/transfer is in progress, safe eject warns and does NOT eject on Keep Mounted
    transfer.beginEditSave();
    await tester.tap(find.text('Eject'));
    await tester.pumpAndSettle();
    expect(find.text('Transfer or save in progress'), findsOneWidget);
    await tester.tap(find.text('Keep Mounted'));
    await tester.pumpAndSettle();
    verifyNever(() => bridge.ejectUsbDevice(99));

    // 3. Once idle, safe eject calls native eject and shows confirmation SnackBar
    transfer.endEditSave();
    await tester.tap(find.text('Eject'));
    await tester.pumpAndSettle();
    verify(() => bridge.ejectUsbDevice(99)).called(1);
    expect(find.textContaining('safely unmounted & cache flushed'), findsOneWidget);
    overview.dispose();
    transfer.dispose();
  });
}
