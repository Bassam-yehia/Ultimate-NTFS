import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'features/home/home_screen.dart';
import 'features/home/storage_overview_controller.dart';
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

/// Root widget for NovaFiles configured with Material 3 and Provider.
class NovaFilesApp extends StatefulWidget {
  final StorageRepository? repositoryOverride;
  final UserStoragePreferences? preferencesOverride;

  const NovaFilesApp({
    super.key,
    this.repositoryOverride,
    this.preferencesOverride,
  });

  @override
  State<NovaFilesApp> createState() => _NovaFilesAppState();
}

class _NovaFilesAppState extends State<NovaFilesApp> {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late final ThemeController _themeController;
  late final UserStoragePreferences _preferences;
  late final StorageRepository _repository;
  late final FileTransferService _transferService;
  late final ArchiveService _archiveService;

  @override
  void initState() {
    super.initState();
    _themeController = ThemeController();
    _preferences = widget.preferencesOverride ?? UserStoragePreferences();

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

    _transferService = FileTransferService(_repository);
    _archiveService = ArchiveService(_repository);

    _preferences.load().then((_) {
      if (mounted) {
        _themeController.applyThemeModeName(_preferences.themeModeName);
      }
    });
  }

  @override
  void dispose() {
    _themeController.dispose();
    if (widget.preferencesOverride == null) {
      _preferences.dispose();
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
      child: Consumer<ThemeController>(
        builder: (context, themeController, _) {
          return MaterialApp(
            navigatorKey: _navigatorKey,
            title: 'Ultimate NTFS',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            darkTheme: AppTheme.dark(),
            themeMode: themeController.themeMode,
            builder: (context, child) => TransferOverlayListener(
              navigatorKey: _navigatorKey,
              child: child ?? const SizedBox.shrink(),
            ),
            home: const HomeScreen(),
          );
        },
      ),
    );
  }
}
