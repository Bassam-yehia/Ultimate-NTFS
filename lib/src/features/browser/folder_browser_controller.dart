import 'package:flutter/foundation.dart';

import '../../core/utils/formatters.dart';
import '../../storage/domain/file_entry.dart';
import '../../storage/domain/storage_volume.dart';
import '../../storage/domain/transfer_models.dart';
import '../../storage/services/storage_repository.dart';

/// State controller for browsing folders, sorting, searching, and multi-selection.
class FolderBrowserController extends ChangeNotifier {
  final StorageRepository _repository;

  StorageVolumeInfo _volume;
  String _currentPath;
  bool _includeHidden;

  List<FileEntry> _entries = const [];
  List<FileEntry> _searchResults = const [];
  final Set<String> _selectedPaths = {};

  SortField _sortField = SortField.name;
  SortOrder _sortOrder = SortOrder.ascending;
  BrowserViewMode _viewMode = BrowserViewMode.list;

  bool _isLoading = false;
  bool _isSearching = false;
  String _searchQuery = '';
  String? _errorMessage;
  CancellationToken? _searchToken;

  FolderBrowserController({
    required this._repository,
    required this._volume,
    String initialPath = '/',
    this._includeHidden = false,
  }) : _currentPath = initialPath;

  StorageVolumeInfo get volume => _volume;
  String get currentPath => _currentPath;
  bool get includeHidden => _includeHidden;
  SortField get sortField => _sortField;
  SortOrder get sortOrder => _sortOrder;
  BrowserViewMode get viewMode => _viewMode;
  bool get isLoading => _isLoading;
  bool get isSearching => _isSearching;
  String get searchQuery => _searchQuery;
  String? get errorMessage => _errorMessage;
  bool get isSelectionMode => _selectedPaths.isNotEmpty;
  int get selectedCount => _selectedPaths.length;

  List<FileEntry> get visibleEntries {
    final source = _searchQuery.trim().isNotEmpty ? _searchResults : _entries;
    return _sortedEntries(source);
  }

  List<FileEntry> get selectedEntries {
    return visibleEntries
        .where((e) => _selectedPaths.contains(e.path))
        .toList(growable: false);
  }

  bool isSelected(FileEntry entry) => _selectedPaths.contains(entry.path);

  List<({String label, String path})> get breadcrumbs {
    final crumbs = <({String label, String path})>[
      (label: _volume.label, path: '/'),
    ];
    if (_currentPath == '/' || _currentPath.isEmpty) return crumbs;
    final parts = _currentPath.split('/').where((s) => s.isNotEmpty);
    String built = '';
    for (final part in parts) {
      built = '$built/$part';
      crumbs.add((label: part, path: built));
    }
    return crumbs;
  }

  void updateVolume(StorageVolumeInfo updated) {
    _volume = updated;
    notifyListeners();
  }

  Future<void> loadDirectory([String? path, bool silent = false]) async {
    final changingPath = path != null && path != _currentPath;
    if (path != null) {
      _currentPath = path;
      _selectedPaths.clear();
      _searchQuery = '';
      _searchResults = const [];
    }
    if (!silent || changingPath || _entries.isEmpty) {
      _isLoading = true;
    }
    _errorMessage = null;
    notifyListeners();

    try {
      _entries = await _repository.listDirectory(
        _volume,
        _currentPath,
        includeHidden: _includeHidden,
      );
    } catch (e) {
      _errorMessage = e.toString();
      _entries = const [];
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> openFolder(FileEntry folder) async {
    if (!folder.isDirectory) return;
    await loadDirectory(folder.path);
  }

  Future<bool> navigateUp() async {
    if (_selectedPaths.isNotEmpty) {
      clearSelection();
      return true;
    }
    if (_searchQuery.trim().isNotEmpty) {
      clearSearch();
      return true;
    }
    if (_currentPath == '/' || _currentPath.isEmpty) {
      return false;
    }
    await loadDirectory(Formatters.parentPath(_currentPath));
    return true;
  }

  void setSort(SortField field, SortOrder order) {
    _sortField = field;
    _sortOrder = order;
    notifyListeners();
  }

  void toggleViewMode() {
    _viewMode = _viewMode == BrowserViewMode.list
        ? BrowserViewMode.grid
        : BrowserViewMode.list;
    notifyListeners();
  }

  Future<void> setIncludeHidden(bool value) async {
    if (_includeHidden == value) return;
    _includeHidden = value;
    await loadDirectory();
  }

  void toggleSelection(FileEntry entry) {
    if (_selectedPaths.contains(entry.path)) {
      _selectedPaths.remove(entry.path);
    } else {
      _selectedPaths.add(entry.path);
    }
    notifyListeners();
  }

  void selectAll() {
    for (final entry in visibleEntries) {
      _selectedPaths.add(entry.path);
    }
    notifyListeners();
  }

  void clearSelection() {
    _selectedPaths.clear();
    notifyListeners();
  }

  Future<void> runSearch(String query) async {
    _searchToken?.cancel();
    _searchQuery = query;
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      _isSearching = false;
      _searchResults = const [];
      notifyListeners();
      return;
    }

    final token = CancellationToken();
    _searchToken = token;
    _isSearching = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await _repository.search(
        _volume,
        _currentPath,
        trimmed,
        includeHidden: _includeHidden,
        cancelToken: token,
      );
      if (!token.isCancelled) {
        _searchResults = results;
      }
    } catch (e) {
      if (!token.isCancelled) {
        _errorMessage = e.toString();
      }
    } finally {
      if (!token.isCancelled) {
        _isSearching = false;
        notifyListeners();
      }
    }
  }

  void clearSearch() {
    _searchToken?.cancel();
    _searchQuery = '';
    _searchResults = const [];
    _isSearching = false;
    notifyListeners();
  }

  Future<void> createFolder(String name) async {
    await _repository.createDirectory(_volume, _currentPath, name);
    await loadDirectory(null, true);
  }

  Future<void> createFile(String name) async {
    await _repository.createFile(_volume, _currentPath, name);
    await loadDirectory(null, true);
  }

  Future<void> renameEntry(FileEntry entry, String newName) async {
    await _repository.rename(_volume, entry.path, newName);
    _selectedPaths.remove(entry.path);
    await loadDirectory(null, true);
  }

  Future<void> deleteSelected() async {
    final targets = List<FileEntry>.from(selectedEntries);
    for (final entry in targets) {
      await _repository.delete(_volume, entry.path, recursive: true);
    }
    _selectedPaths.clear();
    await loadDirectory(null, true);
  }

  Future<void> deleteSingle(FileEntry entry) async {
    await _repository.delete(_volume, entry.path, recursive: true);
    _selectedPaths.remove(entry.path);
    await loadDirectory(null, true);
  }

  Future<int> calculateFolderSize(FileEntry entry) {
    return _repository.calculateFolderSize(_volume, entry.path);
  }

  List<FileEntry> _sortedEntries(List<FileEntry> input) {
    final list = List<FileEntry>.from(input);
    list.sort((a, b) {
      if (a.isDirectory != b.isDirectory) {
        return a.isDirectory ? -1 : 1;
      }
      int cmp;
      switch (_sortField) {
        case SortField.name:
          cmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
        case SortField.size:
          cmp = a.sizeBytes.compareTo(b.sizeBytes);
        case SortField.dateModified:
          final aMs = a.modifiedAt?.millisecondsSinceEpoch ?? 0;
          final bMs = b.modifiedAt?.millisecondsSinceEpoch ?? 0;
          cmp = aMs.compareTo(bMs);
        case SortField.type:
          cmp = a.extension.compareTo(b.extension);
          if (cmp == 0) {
            cmp = a.name.toLowerCase().compareTo(b.name.toLowerCase());
          }
      }
      return _sortOrder == SortOrder.ascending ? cmp : -cmp;
    });
    return list;
  }

  @override
  void dispose() {
    _searchToken?.cancel();
    super.dispose();
  }
}
