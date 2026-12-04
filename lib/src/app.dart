import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../l10n/app_localizations.dart';
import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';
import 'features/home/storage_overview_controller.dart';
import 'features/security/app_lock_controller.dart';
import 'features/security/app_lock_screen.dart';
import 'features/transfer/transfer_controller.dart';
import 'features/transfer/transfer_overlay_widgets.dart';
import 'storage/data/internal_storage_provider.dart';
import 'storage/data/native_storage_bridge.dart';
import 'storage/data/native_usb_storage_provider.dart';
import 'storage/data/saf_storage_provider.dart';
import 'storage/services/archive_service.dart';
import 'storage/services/favorites_recent_service.dart';
import 'storage/services/file_transfer_service.dart';
import 'storage/services/storage_repository.dart';

/// Root application state for theme selection.
class ThemeController extends ChangeNotifier {
  ThemeMode _themeMode = ThemeMode.system;

  ThemeMode get themeMode => _themeMode;

  void setThemeMode(ThemeMode mode) {
    if (_themeMode == mode) return;
    _themeMode = mode;
    notifyListeners();
  }

  void applyThemeModeName(String name) {
    final mode = switch (name) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    setThemeMode(mode);
  }
}

/// Root widget for Ultimate NTFS configured with Material 3, localization, App Lock, and Provider.
class NovaFilesApp extends StatefulWidget {
  final StorageRepository? repositoryOverride;
  final UserStoragePreferences? preferencesOverride;
  final AppLockController? appLockOverride;
  final Locale? localeOverride;

  const NovaFilesApp({
    super.key,
    this.repositoryOverride,
    this.preferencesOverride,
    this.appLockOverride,
    this.localeOverride,
  });

  @override
  State<NovaFilesApp> createState() => _NovaFilesAppState();
}

class _NovaFilesAppState extends State<NovaFilesApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final ThemeController _themeController;
  late final UserStoragePreferences _preferences;
  late final AppLockController _appLockController;
  late final StorageRepository _repository;
  late final FileTransferService _transferService;
  late final ArchiveService _archiveService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _themeController = ThemeController();
    _preferences = widget.preferencesOverride ?? UserStoragePreferences();
    _appLockController = widget.appLockOverride ?? AppLockController();

    if (widget.repositoryOverride != null) {
      _repository = widget.repositoryOverride!;
    } else {
      final bridge = NativeStorageBridge();
      final internal = InternalStorageProvider(bridge: bridge);
      final saf = SafStorageProvider();
      final usb = NativeUsbStorageProvider(bridge);
      _repository = StorageRepository(
        bridge: bridge,
        safProvider: saf,
        providers: [internal, saf, usb],
      );
    }

    _repository.onSystemPromptLaunched =
        _appLockController.suppressNextResumeLock;

    _transferService = FileTransferService(_repository);
    _archiveService = ArchiveService(_repository);

    _preferences.load().then((_) {
      if (mounted) {
        _themeController.applyThemeModeName(_preferences.themeModeName);
      }
    });
    if (!_appLockController.isInitialized) {
      _appLockController.initialize();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appLockController.onLifecycleChanged(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _themeController.dispose();
    if (widget.preferencesOverride == null) {
      _preferences.dispose();
    }
    if (widget.appLockOverride == null) {
      _appLockController.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeController>.value(value: _themeController),
        ChangeNotifierProvider<UserStoragePreferences>.value(
          value: _preferences,
        ),
        ChangeNotifierProvider<AppLockController>.value(
          value: _appLockController,
        ),
        Provider<StorageRepository>.value(value: _repository),
        ChangeNotifierProvider<StorageOverviewController>(
          create: (_) => StorageOverviewController(_repository),
        ),
        ChangeNotifierProvider<TransferController>(
          create: (_) => TransferController(
            transferService: _transferService,
            archiveService: _archiveService,
          ),
        ),
      ],
      child: Consumer2<ThemeController, UserStoragePreferences>(
        builder: (context, themeController, prefs, _) {
          final selectedLocale = widget.localeOverride ??
              (prefs.localeCode != null ? Locale(prefs.localeCode!) : null);

          return MaterialApp(
            navigatorKey: _navigatorKey,
            onGenerateTitle: (context) =>
                AppLocalizations.of(context)?.appTitle ?? 'Ultimate NTFS',
            debugShowCheckedModeBanner: false,
            locale: selectedLocale,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            theme: AppTheme.light(locale: selectedLocale),
            darkTheme: AppTheme.dark(locale: selectedLocale),
            themeMode: themeController.themeMode,
            builder: (context, child) => AppLockGate(
              child: TransferOverlayListener(
                navigatorKey: _navigatorKey,
                child: child ?? const SizedBox.shrink(),
              ),
            ),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
