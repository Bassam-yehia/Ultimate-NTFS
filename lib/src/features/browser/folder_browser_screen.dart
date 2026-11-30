import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/file_icon_badge.dart';
import '../../core/widgets/ntfs_health_sheet.dart';
import '../../core/widgets/state_views.dart';
import '../../storage/domain/file_entry.dart';
import '../../storage/domain/storage_volume.dart';
import '../../storage/domain/transfer_models.dart';
import '../../storage/services/favorites_recent_service.dart';
import '../../storage/services/storage_repository.dart';
import '../home/storage_overview_controller.dart';
import '../preview/file_preview_sheet.dart';
import '../transfer/transfer_controller.dart';
import '../transfer/transfer_overlay_widgets.dart';
import 'folder_browser_controller.dart';

class FolderBrowserScreen extends StatefulWidget {
  final StorageVolumeInfo volume;
  final String initialPath;

  const FolderBrowserScreen({
    super.key,
    required this.volume,
    this.initialPath = '/',
  });

  @override
  State<FolderBrowserScreen> createState() => _FolderBrowserScreenState();
}

class _FolderBrowserScreenState extends State<FolderBrowserScreen> {
  late final FolderBrowserController _controller;
  final TextEditingController _searchCtrl = TextEditingController();
  bool _showSearchBar = false;

  @override
  void initState() {
    super.initState();
    final repo = context.read<StorageRepository>();
    final prefs = context.read<UserStoragePreferences>();
    _controller = FolderBrowserController(
      repository: repo,
      volume: widget.volume,
      initialPath: widget.initialPath,
      includeHidden: prefs.showHiddenFiles,
    );
    _controller.loadDirectory();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overview = context.watch<StorageOverviewController>();
    final latestVol = overview.volumeById(widget.volume.id);
    if (latestVol != null &&
        (latestVol.status != _controller.volume.status ||
            latestVol.usbDeviceId != _controller.volume.usbDeviceId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.updateVolume(latestVol);
      });
    }

    final volumeDisconnected = widget.volume.isUsb && latestVol == null;

    return ChangeNotifierProvider<FolderBrowserController>.value(
      value: _controller,
      child: Consumer2<FolderBrowserController, TransferController>(
        builder: (context, browser, transfer, _) {
          final isReadOnly = browser.volume.isReadOnly || volumeDisconnected;

          return PopScope(
            canPop: !browser.isSelectionMode &&
                !_showSearchBar &&
                browser.currentPath == '/',
            onPopInvokedWithResult: (didPop, _) async {
              if (didPop) return;
              if (_showSearchBar && !browser.isSelectionMode) {
                setState(() => _showSearchBar = false);
                _searchCtrl.clear();
                browser.clearSearch();
                return;
              }
              final handled = await browser.navigateUp();
              if (!handled && context.mounted) {
                Navigator.of(context).pop();
              }
            },
            child: Scaffold(
              appBar: _buildAppBar(context, browser, transfer, isReadOnly),
              body: Column(
                children: [
                  if (volumeDisconnected)
                    _StatusWarningBanner(
                      icon: Icons.usb_off_rounded,
                      color: Theme.of(context).colorScheme.errorContainer,
                      text:
                          'USB drive disconnected. Return home or reconnect the drive.',
                    )
                  else if (browser.volume.isReadOnly)
                    _StatusWarningBanner(
                      icon: Icons.lock_outline_rounded,
                      color: Theme.of(context).colorScheme.tertiaryContainer,
                      text: browser.volume.statusMessage ??
                          'Mounted read-only (${browser.volume.filesystemFormat}). Copy from drive works; modifications are disabled.',
                      actionLabel: browser.volume.isNtfs ? 'Recovery' : null,
                      onAction: browser.volume.isNtfs
                          ? () => showNtfsHealthAndRecoverySheet(
                                context: context,
                                volume: browser.volume,
                                onEject: browser.volume.usbDeviceId != null
                                    ? () => _ejectAndClose(context, browser)
                                    : null,
                              )
                          : null,
                    ),
                  _BreadcrumbBar(
                    crumbs: browser.breadcrumbs,
                    onTap: (path) => browser.loadDirectory(path),
                  ),
                  Expanded(
                    child: _buildBody(context, browser, transfer, isReadOnly),
                  ),
                ],
              ),
              bottomNavigationBar: browser.isSelectionMode
                  ? _SelectionActionBar(
                      selected: browser.selectedEntries,
                      isReadOnly: isReadOnly,
                      onCopy: () => _handleClipboard(
                        ClipboardOperation.copy,
                        browser,
                        transfer,
                      ),
                      onCut: () => _handleClipboard(
                        ClipboardOperation.cut,
                        browser,
                        transfer,
                      ),
                      onDelete: () => _confirmDeleteSelected(context, browser),
                      onCompress: () => _promptCompress(
                        context,
                        browser,
                        transfer,
                      ),
                      onRename: browser.selectedCount == 1
                          ? () => _promptRename(
                              context,
                              browser,
                              browser.selectedEntries.first,
                            )
                          : null,
                      onShare: () => _shareSelected(context, browser),
                      onDetails: browser.selectedCount == 1
                          ? () => showEntryDetailsSheet(
                              context: context,
                              volume: browser.volume,
                              entry: browser.selectedEntries.first,
                              onExtractZip: browser
                                      .selectedEntries.first.isZipArchive
                                  ? () => _extractArchive(
                                        context,
                                        browser,
                                        transfer,
                                        browser.selectedEntries.first,
                                      )
                                  : null,
                              onFileSaved: () {
                                browser.loadDirectory();
                                context.read<StorageOverviewController>().refresh(silent: true);
                              },
                            )
                          : null,
                    )
                  : (transfer.clipboard != null && !transfer.clipboard!.isEmpty)
                      ? ClipboardActionBar(
                          targetLabel: browser.volume.label,
                          targetIsReadOnly: isReadOnly,
                          onClear: transfer.clearClipboard,
                          onPaste: () => _pasteHere(context, browser, transfer),
                        )
                      : null,
              floatingActionButton: (!browser.isSelectionMode && !isReadOnly)
                  ? FloatingActionButton(
                      onPressed: () => _showCreateMenu(context, browser),
                      tooltip: 'New',
                      child: const Icon(Icons.add_rounded),
                    )
                  : null,
            ),
          );
        },
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
    bool isReadOnly,
  ) {
    if (browser.isSelectionMode) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: browser.clearSelection,
        ),
        title: Text('${browser.selectedCount} selected'),
        actions: [
          TextButton(
            onPressed: browser.selectAll,
            child: const Text('Select all'),
          ),
        ],
      );
    }

    if (_showSearchBar) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () {
            setState(() => _showSearchBar = false);
            _searchCtrl.clear();
            browser.clearSearch();
          },
        ),
        title: TextField(
          controller: _searchCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Search in folder...',
            border: InputBorder.none,
          ),
          onChanged: (q) => browser.runSearch(q),
        ),
        actions: [
          if (_searchCtrl.text.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.clear_rounded),
              onPressed: () {
                _searchCtrl.clear();
                browser.clearSearch();
              },
            ),
        ],
      );
    }

    return AppBar(
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            browser.volume.label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          Text(
            '${browser.volume.isNtfs ? browser.volume.ntfsStatusLabel : browser.volume.filesystemFormat} · ${browser.visibleEntries.length} items',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
      actions: [
        if (browser.volume.isUsb && browser.volume.usbDeviceId != null)
          IconButton(
            tooltip: 'Safely eject USB',
            icon: const Icon(Icons.eject_rounded),
            onPressed: () => _ejectAndClose(context, browser),
          ),
        IconButton(
          tooltip: 'Search',
          icon: const Icon(Icons.search_rounded),
          onPressed: () => setState(() => _showSearchBar = true),
        ),
        IconButton(
          tooltip: browser.viewMode == BrowserViewMode.list
              ? 'Grid view'
              : 'List view',
          icon: Icon(
            browser.viewMode == BrowserViewMode.list
                ? Icons.grid_view_rounded
                : Icons.view_list_rounded,
          ),
          onPressed: browser.toggleViewMode,
        ),
        PopupMenuButton<String>(
          onSelected: (action) => _handleMenuAction(
            context,
            action,
            browser,
            isReadOnly,
          ),
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'sort', child: Text('Sort by...')),
            const PopupMenuItem(value: 'refresh', child: Text('Refresh')),
            const PopupMenuItem(value: 'select_all', child: Text('Select all')),
            CheckedPopupMenuItem(
              value: 'hidden',
              checked: browser.includeHidden,
              child: const Text('Show hidden files'),
            ),
            if (browser.volume.isUsb && browser.volume.usbDeviceId != null)
              const PopupMenuItem(value: 'eject', child: Text('Safely eject USB')),
          ],
        ),
      ],
    );
  }

  Widget _buildBody(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
    bool isReadOnly,
  ) {
    if (browser.isLoading || browser.isSearching) {
      return const LoadingListPlaceholder();
    }
    if (browser.errorMessage != null) {
      return ErrorStateView(
        message: browser.errorMessage!,
        onRetry: () => browser.loadDirectory(),
      );
    }

    final items = browser.visibleEntries;
    if (items.isEmpty) {
      return EmptyStateView(
        icon: Icons.folder_open_rounded,
        title: browser.searchQuery.isNotEmpty
            ? 'No matching files'
            : 'This folder is empty',
        message: browser.searchQuery.isNotEmpty
            ? 'Try a different keyword.'
            : (isReadOnly
                ? 'No files in this directory.'
                : 'Tap + to create a folder or paste copied items here.'),
        actionLabel: (!isReadOnly && browser.searchQuery.isEmpty)
            ? 'New Folder'
            : null,
        onAction: (!isReadOnly && browser.searchQuery.isEmpty)
            ? () => _promptCreateFolder(context, browser)
            : null,
      );
    }

    return RefreshIndicator(
      onRefresh: () => browser.loadDirectory(),
      child: browser.viewMode == BrowserViewMode.list
          ? ListView.builder(
              itemCount: items.length,
              itemExtent: 72,
              itemBuilder: (context, index) {
                final entry = items[index];
                return _FileListTile(
                  entry: entry,
                  selected: browser.isSelected(entry),
                  selectionMode: browser.isSelectionMode,
                  onTap: () => _onEntryTap(context, browser, transfer, entry),
                  onLongPress: () => browser.toggleSelection(entry),
                  onMoreTap: () => _showEntryQuickMenu(
                    context,
                    browser,
                    transfer,
                    entry,
                    isReadOnly,
                  ),
                );
              },
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 840
                    ? 5
                    : (constraints.maxWidth >= 600 ? 4 : 3);
                return GridView.builder(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    mainAxisSpacing: AppSpacing.sm,
                    crossAxisSpacing: AppSpacing.sm,
                    childAspectRatio: 0.88,
                  ),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final entry = items[index];
                    return _FileGridCard(
                      entry: entry,
                      selected: browser.isSelected(entry),
                      onTap: () =>
                          _onEntryTap(context, browser, transfer, entry),
                      onLongPress: () => browser.toggleSelection(entry),
                    );
                  },
                );
              },
            ),
    );
  }

  Future<void> _onEntryTap(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
    FileEntry entry,
  ) async {
    if (browser.isSelectionMode) {
      browser.toggleSelection(entry);
      return;
    }
    if (entry.isDirectory) {
      await browser.openFolder(entry);
      return;
    }

    await context.read<UserStoragePreferences>().recordRecentAccess(entry);
    if (!context.mounted) return;
    await showEntryDetailsSheet(
      context: context,
      volume: browser.volume,
      entry: entry,
      onExtractZip: entry.isZipArchive
          ? () => _extractArchive(context, browser, transfer, entry)
          : null,
      onFileSaved: () {
        browser.loadDirectory();
        context.read<StorageOverviewController>().refresh(silent: true);
      },
    );
  }

  Future<void> _ejectAndClose(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    final ejected = await confirmAndSafelyEjectUsb(
      context: context,
      volume: browser.volume,
      overview: context.read<StorageOverviewController>(),
      transfer: context.read<TransferController>(),
    );
    if (ejected && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  Future<void> _handleMenuAction(
    BuildContext context,
    String action,
    FolderBrowserController browser,
    bool isReadOnly,
  ) async {
    switch (action) {
      case 'sort':
        await _showSortSheet(context, browser);
      case 'refresh':
        await browser.loadDirectory();
      case 'select_all':
        browser.selectAll();
      case 'hidden':
        await browser.setIncludeHidden(!browser.includeHidden);
      case 'eject':
        await _ejectAndClose(context, browser);
    }
  }

  Future<void> _showSortSheet(
    BuildContext context,
    FolderBrowserController browser,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Sort files by',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              RadioGroup<SortField>(
                groupValue: browser.sortField,
                onChanged: (f) {
                  if (f != null) {
                    browser.setSort(f, browser.sortOrder);
                    Navigator.of(sheetCtx).pop();
                  }
                },
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final field in SortField.values)
                      RadioListTile<SortField>(
                        value: field,
                        title: Text(switch (field) {
                          SortField.name => 'Name',
                          SortField.size => 'Size',
                          SortField.dateModified => 'Date modified',
                          SortField.type => 'Type',
                        }),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                title: const Text('Ascending order'),
                value: browser.sortOrder == SortOrder.ascending,
                onChanged: (asc) {
                  browser.setSort(
                    browser.sortField,
                    asc ? SortOrder.ascending : SortOrder.descending,
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _handleClipboard(
    ClipboardOperation op,
    FolderBrowserController browser,
    TransferController transfer,
  ) {
    transfer.setClipboard(
      operation: op,
      sourceVolumeId: browser.volume.id,
      entries: browser.selectedEntries,
    );
    browser.clearSelection();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          op == ClipboardOperation.cut
              ? 'Ready to move. Navigate to destination and tap Paste here.'
              : 'Copied. Navigate to destination and tap Paste here.',
        ),
      ),
    );
  }

  Future<void> _pasteHere(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
  ) async {
    final clip = transfer.clipboard;
    if (clip == null) return;
    final overview = context.read<StorageOverviewController>();
    final srcVol = overview.volumeById(clip.sourceVolumeId);
    if (srcVol == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Source drive is no longer connected.'),
        ),
      );
      return;
    }

    final result = await transfer.pasteClipboard(
      sourceVolume: srcVol,
      targetVolume: browser.volume,
      targetDirectoryPath: browser.currentPath,
    );
    if (!context.mounted) return;
    if (result != null) {
      await browser.loadDirectory();
      await overview.refresh();
    }
    if (context.mounted) {
      final msg = transfer.errorMessage ?? transfer.statusMessage;
      if (msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _showCreateMenu(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.create_new_folder_rounded),
              title: const Text('New folder'),
              onTap: () {
                Navigator.of(ctx).pop();
                _promptCreateFolder(context, browser);
              },
            ),
            ListTile(
              leading: const Icon(Icons.note_add_rounded),
              title: const Text('New empty file'),
              onTap: () {
                Navigator.of(ctx).pop();
                _promptCreateFile(context, browser);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _promptCreateFolder(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    final name = await _promptTextDialog(
      context,
      title: 'Create folder',
      hint: 'Folder name',
      confirmLabel: 'Create',
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    try {
      await browser.createFolder(name);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _promptCreateFile(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    final name = await _promptTextDialog(
      context,
      title: 'Create file',
      hint: 'notes.txt',
      confirmLabel: 'Create',
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    try {
      await browser.createFile(name);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _promptRename(
    BuildContext context,
    FolderBrowserController browser,
    FileEntry entry,
  ) async {
    final newName = await _promptTextDialog(
      context,
      title: 'Rename',
      initialValue: entry.name,
      confirmLabel: 'Rename',
    );
    if (newName == null ||
        newName.isEmpty ||
        newName == entry.name ||
        !context.mounted) {
      return;
    }
    try {
      await browser.renameEntry(entry, newName);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _confirmDeleteSelected(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    final count = browser.selectedCount;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete permanently?'),
        content: Text(
          'Permanently delete $count selected item${count == 1 ? '' : 's'}? This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await browser.deleteSelected();
      if (context.mounted) {
        await context.read<StorageOverviewController>().refresh();
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _promptCompress(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
  ) async {
    final defaultName = browser.selectedCount == 1
        ? '${browser.selectedEntries.first.name}.zip'
        : 'archive.zip';
    final name = await _promptTextDialog(
      context,
      title: 'Compress to ZIP',
      initialValue: defaultName,
      confirmLabel: 'Compress',
    );
    if (name == null || name.isEmpty || !context.mounted) return;
    final created = await transfer.compressToZip(
      sourceVolume: browser.volume,
      entries: browser.selectedEntries,
      targetVolume: browser.volume,
      targetDirectoryPath: browser.currentPath,
      archiveName: name,
    );
    if (!context.mounted) return;
    browser.clearSelection();
    if (created != null) {
      await browser.loadDirectory();
    }
    if (context.mounted) {
      final msg = transfer.errorMessage ?? transfer.statusMessage;
      if (msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _extractArchive(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
    FileEntry zipEntry,
  ) async {
    final result = await transfer.extractZip(
      sourceVolume: browser.volume,
      zipEntry: zipEntry,
      targetVolume: browser.volume,
      targetDirectoryPath: browser.currentPath,
    );
    if (!context.mounted) return;
    if (result != null) {
      await browser.loadDirectory();
    }
    if (context.mounted) {
      final msg = transfer.errorMessage ?? transfer.statusMessage;
      if (msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _shareSelected(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    final files = browser.selectedEntries.where((e) => !e.isDirectory).toList();
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select one or more files to share.')),
      );
      return;
    }
    try {
      await context.read<StorageRepository>().shareEntries(files);
      browser.clearSelection();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _showEntryQuickMenu(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
    FileEntry entry,
    bool isReadOnly,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: FileIconBadge(entry: entry, size: 36),
              title: Text(entry.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              subtitle: Text(
                entry.isDirectory
                    ? 'Folder'
                    : Formatters.formatBytes(entry.sizeBytes),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: const Text('Properties & Preview'),
              onTap: () {
                Navigator.of(ctx).pop();
                showEntryDetailsSheet(
                  context: context,
                  volume: browser.volume,
                  entry: entry,
                  onExtractZip: entry.isZipArchive && !isReadOnly
                      ? () => _extractArchive(context, browser, transfer, entry)
                      : null,
                  onFileSaved: () {
                    browser.loadDirectory();
                    context.read<StorageOverviewController>().refresh(silent: true);
                  },
                );
              },
            ),
            if (!isReadOnly)
              ListTile(
                leading: const Icon(Icons.drive_file_rename_outline_rounded),
                title: const Text('Rename'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _promptRename(context, browser, entry);
                },
              ),
            if (!isReadOnly)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: const Text('Delete'),
                onTap: () async {
                  Navigator.of(ctx).pop();
                  browser.toggleSelection(entry);
                  await _confirmDeleteSelected(context, browser);
                },
              ),
          ],
        ),
      ),
    );
  }

  Future<String?> _promptTextDialog(
    BuildContext context, {
    required String title,
    String? hint,
    String initialValue = '',
    required String confirmLabel,
  }) {
    final ctrl = TextEditingController(text: initialValue);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: InputDecoration(hintText: hint),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
  }
}

class _StatusWarningBanner extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _StatusWarningBanner({
    required this.icon,
    required this.color,
    required this.text,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: color,
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      child: Row(
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodySmall),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
        ],
      ),
    );
  }
}

class _BreadcrumbBar extends StatelessWidget {
  final List<({String label, String path})> crumbs;
  final ValueChanged<String> onTap;

  const _BreadcrumbBar({required this.crumbs, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: crumbs.length,
        separatorBuilder: (_, _) => const Icon(Icons.chevron_right_rounded, size: 18),
        itemBuilder: (context, idx) {
          final crumb = crumbs[idx];
          final isLast = idx == crumbs.length - 1;
          return Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: isLast ? null : () => onTap(crumb.path),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  crumb.label,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: isLast ? FontWeight.w700 : FontWeight.w500,
                        color: isLast
                            ? Theme.of(context).colorScheme.primary
                            : Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _FileListTile extends StatelessWidget {
  final FileEntry entry;
  final bool selected;
  final bool selectionMode;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback onMoreTap;

  const _FileListTile({
    required this.entry,
    required this.selected,
    required this.selectionMode,
    required this.onTap,
    required this.onLongPress,
    required this.onMoreTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      selected: selected,
      selectedTileColor: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
      onTap: onTap,
      onLongPress: onLongPress,
      leading: selectionMode
          ? Checkbox(value: selected, onChanged: (_) => onLongPress())
          : FileIconBadge(entry: entry),
      title: Text(
        entry.name,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w500),
      ),
      subtitle: Text(
        entry.isDirectory
            ? Formatters.formatDateTime(entry.modifiedAt)
            : '${Formatters.formatBytes(entry.sizeBytes)} · ${Formatters.formatDateTime(entry.modifiedAt)}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: selectionMode
          ? null
          : IconButton(
              icon: const Icon(Icons.more_vert_rounded),
              onPressed: onMoreTap,
              tooltip: 'More actions',
            ),
    );
  }
}

class _FileGridCard extends StatelessWidget {
  final FileEntry entry;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _FileGridCard({
    required this.entry,
    required this.selected,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      color: selected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.55)
          : null,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FileIconBadge(entry: entry, size: 48),
              const SizedBox(height: AppSpacing.xs),
              Text(
                entry.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (!entry.isDirectory) ...[
                const SizedBox(height: 2),
                Text(
                  Formatters.formatBytes(entry.sizeBytes),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SelectionActionBar extends StatelessWidget {
  final List<FileEntry> selected;
  final bool isReadOnly;
  final VoidCallback onCopy;
  final VoidCallback onCut;
  final VoidCallback onDelete;
  final VoidCallback onCompress;
  final VoidCallback? onRename;
  final VoidCallback onShare;
  final VoidCallback? onDetails;

  const _SelectionActionBar({
    required this.selected,
    required this.isReadOnly,
    required this.onCopy,
    required this.onCut,
    required this.onDelete,
    required this.onCompress,
    required this.onRename,
    required this.onShare,
    required this.onDetails,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer,
        border: Border(top: BorderSide(color: theme.colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
          child: Row(
            children: [
              _BarButton(icon: Icons.content_copy_rounded, label: 'Copy', onTap: onCopy),
              if (!isReadOnly)
                _BarButton(icon: Icons.content_cut_rounded, label: 'Move', onTap: onCut),
              if (!isReadOnly)
                _BarButton(icon: Icons.delete_outline_rounded, label: 'Delete', onTap: onDelete),
              if (!isReadOnly)
                _BarButton(icon: Icons.archive_outlined, label: 'Zip', onTap: onCompress),
              if (!isReadOnly && onRename != null)
                _BarButton(icon: Icons.edit_outlined, label: 'Rename', onTap: onRename!),
              _BarButton(icon: Icons.share_outlined, label: 'Share', onTap: onShare),
              if (onDetails != null)
                _BarButton(icon: Icons.info_outline_rounded, label: 'Details', onTap: onDetails!),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _BarButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minWidth: 64, minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 22),
              const SizedBox(height: 2),
              Text(label, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ),
      ),
    );
  }
}
