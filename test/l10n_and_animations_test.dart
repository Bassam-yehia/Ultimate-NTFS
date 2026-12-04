import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:nova_files/l10n/app_localizations.dart';
import 'package:nova_files/src/app.dart';
import 'package:nova_files/src/core/widgets/state_views.dart';
import 'package:nova_files/src/features/security/app_lock_controller.dart';
import 'package:nova_files/src/features/security/app_lock_storage.dart';
import 'package:nova_files/src/storage/data/internal_storage_provider.dart';
import 'package:nova_files/src/storage/data/native_storage_bridge.dart';
import 'package:nova_files/src/storage/data/saf_storage_provider.dart';
import 'package:nova_files/src/storage/domain/file_entry.dart';
import 'package:nova_files/src/storage/domain/storage_volume.dart';
import 'package:nova_files/src/storage/services/favorites_recent_service.dart';
import 'package:nova_files/src/storage/services/storage_repository.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';

class _MockBridge extends Mock implements NativeStorageBridge {}

class _MockSaf extends Mock implements SafStorageProvider {}

class _MockBiometric extends Mock implements BiometricAuthClient {}

class _MemoryLockStore implements AppLockStore {
  AppLockConfig? config;

  @override
  Future<void> clear() async => config = null;

  @override
  Future<AppLockConfig?> readConfig() async => config;

  @override
  Future<void> writeConfig(AppLockConfig c) async => config = c;
}

void main() {
  late Directory tempDir;
  late _MockBridge bridge;
  late _MockSaf saf;
  late StorageRepository repo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('novafiles_l10n_test_');
    await Directory(p.join(tempDir.path, 'Docs')).create();
    await File(p.join(tempDir.path, 'Docs', 'readme.txt')).writeAsString('hi');

    bridge = _MockBridge();
    saf = _MockSaf();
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
            totalBytes: 64 * 1024 * 1024 * 1024,
            freeBytes: 32 * 1024 * 1024 * 1024,
          ),
        ],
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
      for (int i = 0; i < 5; i++) {
        try {
          await tempDir.delete(recursive: true);
          break;
        } on PathAccessException {
          await Future<void>.delayed(const Duration(milliseconds: 40));
        }
      }
    }
  });

  testWidgets('All 7 supported locales render HomeScreen cleanly without overflow', (tester) async {
    final expectedStorageLabels = <String, String>{
      'en': 'Storage',
      'ar': 'التخزين',
      'es': 'Almacenamiento',
      'pt': 'Armazenamento',
      'fr': 'Stockage',
      'it': 'Archiviazione',
      'de': 'Speicher',
    };

    for (final entry in expectedStorageLabels.entries) {
      final prefs = UserStoragePreferences();
      await tester.pumpWidget(
        NovaFilesApp(
          repositoryOverride: repo,
          preferencesOverride: prefs,
          localeOverride: Locale(entry.key),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(entry.value),
        findsOneWidget,
        reason: 'Missing localized Storage title for locale ${entry.key}',
      );
      if (entry.key == 'ar') {
        final ctx = tester.element(find.text(entry.value));
        expect(Directionality.of(ctx), TextDirection.rtl);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('Settings language switch updates UI to Arabic RTL and persists preference', (tester) async {
    final prefs = UserStoragePreferences();
    await tester.pumpWidget(
      NovaFilesApp(
        repositoryOverride: repo,
        preferencesOverride: prefs,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    expect(find.text('Language'), findsOneWidget);
    await tester.tap(find.text('Language'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('العربية'));
    await tester.pumpAndSettle();

    expect(prefs.localeCode, 'ar');
    expect(find.text('اللغة'), findsOneWidget);
    final rtlCtx = tester.element(find.text('اللغة'));
    expect(Directionality.of(rtlCtx), TextDirection.rtl);
  });

  testWidgets('Browser uses Shimmer while loading, Staggered list/grid, and RTL breadcrumbs in Arabic', (tester) async {
    final completer = Completer<StorageOverviewSnapshot>();
    when(() => bridge.getStorageOverview()).thenAnswer((_) => completer.future);

    await tester.pumpWidget(
      NovaFilesApp(
        repositoryOverride: repo,
        preferencesOverride: UserStoragePreferences(),
        localeOverride: const Locale('ar'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(find.byType(StorageVolumeShimmerCard), findsOneWidget);
    expect(find.byType(Shimmer), findsOneWidget);

    completer.complete(
      StorageOverviewSnapshot(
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
          ),
        ],
        usbDevices: const [],
      ),
    );
    await tester.pumpAndSettle();

    // Open volume in Arabic RTL -> uses staggered animations & flipped breadcrumbs inside subfolders.
    await tester.tap(find.text('Internal storage'));
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('Docs').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.byType(AnimationLimiter), findsOneWidget);
    expect(find.text('Docs'), findsOneWidget);

    await tester.tap(find.text('Docs'));
    await tester.pump(const Duration(milliseconds: 300));
    for (int i = 0; i < 20; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (find.text('readme.txt').evaluate().isNotEmpty) break;
    }
    await tester.pumpAndSettle();
    expect(find.byType(Transform), findsWidgets);

    // Switch to Grid view and back.
    await tester.tap(find.byIcon(Icons.grid_view_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsOneWidget);
  });

  testWidgets('Settings enables PIN & Fingerprint lock, locks on resume, and unlocks via PIN & Fingerprint', (tester) async {
    final biometrics = _MockBiometric();
    when(() => biometrics.isBiometricAvailable()).thenAnswer((_) async => true);
    when(
      () => biometrics.authenticate(
        localizedReason: any(named: 'localizedReason'),
        signInTitle: any(named: 'signInTitle'),
        cancelButton: any(named: 'cancelButton'),
      ),
    ).thenAnswer((_) async => true);

    final lockCtrl = AppLockController(
      store: _MemoryLockStore(),
      biometrics: biometrics,
    );

    await tester.pumpWidget(
      NovaFilesApp(
        repositoryOverride: repo,
        preferencesOverride: UserStoragePreferences(),
        appLockOverride: lockCtrl,
      ),
    );
    await tester.pumpAndSettle();

    // Open Settings and enable App Lock.
    await tester.tap(find.byIcon(Icons.settings_outlined));
    await tester.pumpAndSettle();

    await tester.tap(find.text('App Lock (PIN / Password)'));
    await tester.pumpAndSettle();

    // Enter 1234 -> confirm 1234.
    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d).last);
      await tester.pump();
    }
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();

    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d).last);
      await tester.pump();
    }
    await tester.tap(find.byIcon(Icons.check_rounded));
    await tester.pumpAndSettle();

    expect(lockCtrl.isEnabled, isTrue);

    // Enable Fingerprint toggle cleanly.
    await tester.tap(find.text('Unlock with Fingerprint'));
    await tester.pumpAndSettle();
    expect(lockCtrl.isBiometricEnabled, isTrue);

    // Have initial biometric cancel so we can test Lock screen + wrong/right PIN entry.
    when(
      () => biometrics.authenticate(
        localizedReason: any(named: 'localizedReason'),
        signInTitle: any(named: 'signInTitle'),
        cancelButton: any(named: 'cancelButton'),
      ),
    ).thenAnswer((_) async => false);

    // Simulate app background & foreground resume -> AppLockScreen appears.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(find.text('Ultimate NTFS Locked'), findsOneWidget);

    // Wrong PIN shows attempt counter; correct PIN 1234 auto-unlocks!
    for (final d in ['9', '9', '9', '9']) {
      await tester.tap(find.text(d).last);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.textContaining('Incorrect PIN'), findsOneWidget);

    for (final d in ['1', '2', '3', '4']) {
      await tester.tap(find.text(d).last);
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(lockCtrl.isLocked, isFalse);
    expect(find.text('Ultimate NTFS Locked'), findsNothing);

    // Now test hardware Fingerprint button unlock flow.
    lockCtrl.lockNow();
    await tester.pumpAndSettle();
    expect(find.text('Ultimate NTFS Locked'), findsOneWidget);

    when(
      () => biometrics.authenticate(
        localizedReason: any(named: 'localizedReason'),
        signInTitle: any(named: 'signInTitle'),
        cancelButton: any(named: 'cancelButton'),
      ),
    ).thenAnswer((_) async => true);

    await tester.ensureVisible(find.text('Use Fingerprint'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use Fingerprint'));
    await tester.pumpAndSettle();
    expect(lockCtrl.isLocked, isFalse);

    expect(AppLocalizations.supportedLocales.length, 7);
    lockCtrl.dispose();
  });
}
