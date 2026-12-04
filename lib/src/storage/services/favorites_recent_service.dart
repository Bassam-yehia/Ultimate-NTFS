import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/l10n/l10n_extensions.dart';
import '../domain/file_entry.dart';

@immutable
class FavoriteItem {
  final String volumeId;
  final String path;
  final String name;
  final bool isDirectory;
  final DateTime addedAt;

  const FavoriteItem({
    required this.volumeId,
    required this.path,
    required this.name,
    required this.isDirectory,
    required this.addedAt,
  });

  String get key => '$volumeId::$path';

  Map<String, dynamic> toJson() => {
        'volumeId': volumeId,
        'path': path,
        'name': name,
        'isDirectory': isDirectory,
        'addedAtMs': addedAt.millisecondsSinceEpoch,
      };

  factory FavoriteItem.fromJson(Map<String, dynamic> json) => FavoriteItem(
        volumeId: json['volumeId'] as String,
        path: json['path'] as String,
        name: json['name'] as String,
        isDirectory: json['isDirectory'] as bool? ?? false,
        addedAt: DateTime.fromMillisecondsSinceEpoch(
          (json['addedAtMs'] as num?)?.toInt() ?? 0,
        ),
      );
}

/// Manages persisted favorites, recent accessed files, and user preferences.
class UserStoragePreferences extends ChangeNotifier {
  static const String _favoritesKey = 'novafiles_favorites_v1';
  static const String _recentKey = 'novafiles_recent_v1';
  static const String _showHiddenKey = 'novafiles_show_hidden_v1';
  static const String _largeFileMbKey = 'novafiles_large_file_mb_v1';
  static const String _themeModeKey = 'novafiles_theme_mode_v1';
  static const String _localeCodeKey = 'novafiles_locale_code_v1';

  List<FavoriteItem> _favorites = const [];
  List<FileEntry> _recentEntries = const [];
  bool _showHiddenFiles = false;
  int _largeFileThresholdMb = 50;
  String _themeModeName = 'system';
  String? _localeCode;
  bool _loaded = false;

  List<FavoriteItem> get favorites => _favorites;
  List<FileEntry> get recentEntries => _recentEntries;
  bool get showHiddenFiles => _showHiddenFiles;
  int get largeFileThresholdMb => _largeFileThresholdMb;
  int get largeFileThresholdBytes => _largeFileThresholdMb * 1024 * 1024;
  String get themeModeName => _themeModeName;
  String? get localeCode => _localeCode;
  bool get isLoaded => _loaded;

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _showHiddenFiles = prefs.getBool(_showHiddenKey) ?? false;
    _largeFileThresholdMb = prefs.getInt(_largeFileMbKey) ?? 50;
    _themeModeName = prefs.getString(_themeModeKey) ?? 'system';
    final savedLocale = prefs.getString(_localeCodeKey);
    _localeCode = (savedLocale != null &&
            AppSupportedLocales.codes.contains(savedLocale))
        ? savedLocale
        : null;

    final favRaw = prefs.getString(_favoritesKey);
    if (favRaw != null && favRaw.isNotEmpty) {
      final decoded = jsonDecode(favRaw);
      if (decoded is List) {
        _favorites = decoded
            .whereType<Map<dynamic, dynamic>>()
            .map((e) => FavoriteItem.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
    }

    final recRaw = prefs.getString(_recentKey);
    if (recRaw != null && recRaw.isNotEmpty) {
      final decoded = jsonDecode(recRaw);
      if (decoded is List) {
        _recentEntries = decoded
            .whereType<Map<dynamic, dynamic>>()
            .map((e) {
              final map = Map<String, dynamic>.from(e);
              return FileEntry.fromJson(
                map,
                volumeId: map['volumeId'] as String? ?? 'internal',
              );
            })
            .toList();
      }
    }

    _loaded = true;
    notifyListeners();
  }

  bool isFavorite(String volumeId, String path) {
    final key = '$volumeId::$path';
    return _favorites.any((f) => f.key == key);
  }

  Future<void> toggleFavorite(FileEntry entry) async {
    final key = '${entry.volumeId}::${entry.path}';
    final updated = List<FavoriteItem>.from(_favorites);
    final idx = updated.indexWhere((f) => f.key == key);
    if (idx >= 0) {
      updated.removeAt(idx);
    } else {
      updated.insert(
        0,
        FavoriteItem(
          volumeId: entry.volumeId,
          path: entry.path,
          name: entry.name,
          isDirectory: entry.isDirectory,
          addedAt: DateTime.now(),
        ),
      );
    }
    _favorites = updated;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _favoritesKey,
      jsonEncode(updated.map((e) => e.toJson()).toList()),
    );
  }

  Future<void> recordRecentAccess(FileEntry entry) async {
    if (entry.isDirectory) return;
    final updated = List<FileEntry>.from(_recentEntries)
      ..removeWhere((r) => r.volumeId == entry.volumeId && r.path == entry.path)
      ..insert(0, entry);
    if (updated.length > 40) {
      updated.removeRange(40, updated.length);
    }
    _recentEntries = updated;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _recentKey,
      jsonEncode(
        updated
            .map(
              (e) => {
                'id': e.id,
                'volumeId': e.volumeId,
                'path': e.path,
                'name': e.name,
                'isDirectory': e.isDirectory,
                'sizeBytes': e.sizeBytes,
                'modifiedMs': e.modifiedAt?.millisecondsSinceEpoch ?? 0,
                'mimeType': e.mimeType,
                'isHidden': e.isHidden,
                'isReadOnly': e.isReadOnly,
                'externalUri': e.externalUri,
              },
            )
            .toList(),
      ),
    );
  }

  Future<void> setShowHiddenFiles(bool value) async {
    _showHiddenFiles = value;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_showHiddenKey, value);
  }

  Future<void> setLargeFileThresholdMb(int mb) async {
    _largeFileThresholdMb = mb;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_largeFileMbKey, mb);
  }

  Future<void> setThemeModeName(String modeName) async {
    _themeModeName = modeName;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, modeName);
  }

  Future<void> setLocaleCode(String? code) async {
    final normalized = (code != null && AppSupportedLocales.codes.contains(code))
        ? code
        : null;
    if (_localeCode == normalized) return;
    _localeCode = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    if (normalized == null) {
      await prefs.remove(_localeCodeKey);
    } else {
      await prefs.setString(_localeCodeKey, normalized);
    }
  }
}
