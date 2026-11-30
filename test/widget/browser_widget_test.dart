import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/src/app.dart';
import 'package:nova_files/src/features/browser/folder_browser_screen.dart';
import 'package:nova_files/src/features/home/storage_overview_controller.dart';
import 'package:nova_files/src/features/transfer/transfer_controller.dart';
import 'package:nova_files/src/features/transfer/transfer_overlay_widgets.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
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

    final bridge = MockBridge();
    final saf = MockSafProvider();
    when(() => bridge.hardwareEvents()).thenAnswer((_) => const Stream.empty());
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
      providers: [InternalStorageProvider()],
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
    await tester.pumpAndSettle();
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
}
