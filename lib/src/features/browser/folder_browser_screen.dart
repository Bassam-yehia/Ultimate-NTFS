import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/l10n/l10n_extensions.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/file_icon_badge.dart';
import '../../core/widgets/motion_widgets.dart';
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
  Set<String> _deletingPaths = const {};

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
    final l10n = context.l10n;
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
                      text: l10n.usbDisconnectedBanner,
                    )
                  else if (browser.volume.isReadOnly)
                    _StatusWarningBanner(
                      icon: Icons.lock_outline_rounded,
                      color: Theme.of(context).colorScheme.tertiaryContainer,
                      text: browser.volume.statusMessage ??
                          l10n.mountedReadOnlyBanner(
                            browser.volume.filesystemFormat,
                          ),
                      actionLabel:
                          browser.volume.isNtfs ? l10n.recoveryAction : null,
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
              bottomNavigationBar: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                child: browser.isSelectionMode
                    ? _SelectionActionBar(
                        key: const ValueKey('browser_selection_bar'),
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
                        onDelete: () =>
                            _confirmDeleteSelected(context, browser),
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
                                  browser.loadDirectory(null, true);
                                  context
                                      .read<StorageOverviewController>()
                                      .refresh(silent: true);
                                },
                              )
                            : null,
                      )
                    : (transfer.clipboard != null && !transfer.clipboard!.isEmpty)
                        ? ClipboardActionBar(
                            key: const ValueKey('browser_clipboard_bar'),
                            targetLabel: browser.volume.label,
                            targetIsReadOnly: isReadOnly,
                            onClear: transfer.clearClipboard,
                            onPaste: () =>
                                _pasteHere(context, browser, transfer),
                          )
                        : const SizedBox.shrink(
                            key: ValueKey('browser_no_bottom_bar'),
                          ),
              ),
              floatingActionButton: (!browser.isSelectionMode && !isReadOnly)
                  ? FloatingActionButton(
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        _showCreateMenu(context, browser);
                      },
                      tooltip: l10n.newButtonTooltip,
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
    final l10n = context.l10n;
    if (browser.isSelectionMode) {
      return AppBar(
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          onPressed: browser.clearSelection,
        ),
        title: Text(l10n.selectedCountLabel(browser.selectedCount)),
        actions: [
          TextButton(
            onPressed: browser.selectAll,
            child: Text(l10n.selectAllLabel),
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
          decoration: InputDecoration(
            hintText: l10n.searchInFolderHint,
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

    final formatLabel = browser.volume.isNtfs
        ? browser.volume.localizedNtfsStatus(l10n)
        : browser.volume.filesystemFormat;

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
            l10n.itemsCountMeta(formatLabel, browser.visibleEntries.length),
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
      actions: [
        if (browser.volume.isUsb && browser.volume.usbDeviceId != null)
          IconButton(
            tooltip: l10n.safelyEjectUsbTooltip,
            icon: const Icon(Icons.eject_rounded),
            onPressed: () => _ejectAndClose(context, browser),
          ),
        IconButton(
          tooltip: l10n.searchTooltip,
          icon: const Icon(Icons.search_rounded),
          onPressed: () => setState(() => _showSearchBar = true),
        ),
        IconButton(
          tooltip: browser.viewMode == BrowserViewMode.list
              ? l10n.gridViewTooltip
              : l10n.listViewTooltip,
          icon: Icon(
            browser.viewMode == BrowserViewMode.list
                ? Icons.grid_view_rounded
                : Icons.view_list_rounded,
          ),
          onPressed: () {
            HapticFeedback.selectionClick();
            browser.toggleViewMode();
          },
        ),
        PopupMenuButton<String>(
          onSelected: (action) => _handleMenuAction(
            context,
            action,
            browser,
            isReadOnly,
          ),
          itemBuilder: (context) => [
            PopupMenuItem(value: 'sort', child: Text(l10n.sortByMenu)),
            PopupMenuItem(value: 'refresh', child: Text(l10n.refreshMenu)),
            PopupMenuItem(
              value: 'select_all',
              child: Text(l10n.selectAllLabel),
            ),
            CheckedPopupMenuItem(
              value: 'hidden',
              checked: browser.includeHidden,
              child: Text(l10n.showHiddenFilesTitle),
            ),
            if (browser.volume.isUsb && browser.volume.usbDeviceId != null)
              PopupMenuItem(
                value: 'eject',
                child: Text(l10n.safelyEjectUsbMenu),
              ),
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
    final l10n = context.l10n;
    final Widget stateChild;

    if (browser.isLoading || browser.isSearching) {
      stateChild = browser.viewMode == BrowserViewMode.list
          ? const LoadingListPlaceholder(key: ValueKey('browser_loading_list'))
          : LayoutBuilder(
              key: const ValueKey('browser_loading_grid'),
              builder: (_, constraints) {
                final cols = constraints.maxWidth >= 840
                    ? 5
                    : (constraints.maxWidth >= 600 ? 4 : 3);
                return LoadingGridPlaceholder(crossAxisCount: cols);
              },
            );
    } else if (browser.errorMessage != null) {
      stateChild = ErrorStateView(
        key: const ValueKey('browser_error'),
        message: browser.errorMessage!,
        onRetry: () => browser.loadDirectory(),
      );
    } else if (browser.visibleEntries.isEmpty) {
      stateChild = EmptyStateView(
        key: const ValueKey('browser_empty'),
        icon: Icons.folder_open_rounded,
        title: browser.searchQuery.isNotEmpty
            ? l10n.noMatchingFilesTitle
            : l10n.folderEmptyTitle,
        message: browser.searchQuery.isNotEmpty
            ? l10n.tryDifferentKeyword
            : (isReadOnly
                ? l10n.noFilesInDirectory
                : l10n.emptyFolderActionHint),
        actionLabel: (!isReadOnly && browser.searchQuery.isEmpty)
            ? l10n.newFolderButton
            : null,
        onAction: (!isReadOnly && browser.searchQuery.isEmpty)
            ? () => _promptCreateFolder(context, browser)
            : null,
      );
    } else {
      final items = browser.visibleEntries;
      final animKey = ValueKey('${browser.currentPath}::${browser.viewMode.name}');
      stateChild = RefreshIndicator(
        key: animKey,
        onRefresh: () => browser.loadDirectory(),
        child: AnimationLimiter(
          child: browser.viewMode == BrowserViewMode.list
              ? ListView.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final entry = items[index];
                    final isDeleting = _deletingPaths.contains(entry.path);
                    return AppStaggeredItem.list(
                      index: index,
                      child: AppAnimatedDeleteWrapper(
                        key: ValueKey(entry.path),
                        isDeleting: isDeleting,
                        child: _FileListTile(
                          entry: entry,
                          selected: browser.isSelected(entry),
                          selectionMode: browser.isSelectionMode,
                          onTap: () => _onEntryTap(
                            context,
                            browser,
                            transfer,
                            entry,
                          ),
                          onLongPress: () => browser.toggleSelection(entry),
                          onMoreTap: () => _showEntryQuickMenu(
                            context,
                            browser,
                            transfer,
                            entry,
                            isReadOnly,
                          ),
                        ),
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
                        final isDeleting = _deletingPaths.contains(entry.path);
                        return AppStaggeredItem.grid(
                          index: index,
                          columnCount: cols,
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 200),
                            opacity: isDeleting ? 0.0 : 1.0,
                            child: AnimatedScale(
                              duration: const Duration(milliseconds: 200),
                              scale: isDeleting ? 0.82 : 1.0,
                              child: _FileGridCard(
                                entry: entry,
                                selected: browser.isSelected(entry),
                                onTap: () => _onEntryTap(
                                  context,
                                  browser,
                                  transfer,
                                  entry,
                                ),
                                onLongPress: () => browser.toggleSelection(entry),
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: stateChild,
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
        browser.loadDirectory(null, true);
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
    final l10n = context.l10n;
    return showModalBottomSheet<void>(
      context: context,
      builder: (sheetCtx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                title: Text(
                  l10n.sortFilesByTitle,
                  style: const TextStyle(fontWeight: FontWeight.w600),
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
                          SortField.name => l10n.sortFieldName,
                          SortField.size => l10n.sortFieldSize,
                          SortField.dateModified => l10n.sortFieldDateModified,
                          SortField.type => l10n.sortFieldType,
                        }),
                      ),
                  ],
                ),
              ),
              const Divider(height: 1),
              SwitchListTile.adaptive(
                title: Text(l10n.ascendingOrderTitle),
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
    HapticFeedback.selectionClick();
    final l10n = context.l10n;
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
              ? l10n.copiedToClipboardMoveSnack
              : l10n.copiedToClipboardCopySnack,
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
    final l10n = context.l10n;
    final overview = context.read<StorageOverviewController>();
    final srcVol = overview.volumeById(clip.sourceVolumeId);
    if (srcVol == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.sourceDriveDisconnectedSnack)),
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
      await browser.loadDirectory(null, true);
      await overview.refresh(silent: true);
    }
    if (context.mounted) {
      final msg = transfer.errorMessage ??
          transfer.statusFeedback?.localize(l10n) ??
          transfer.statusMessage;
      if (msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _showCreateMenu(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.create_new_folder_rounded),
              title: Text(l10n.newFolderMenu),
              onTap: () {
                Navigator.of(ctx).pop();
                _promptCreateFolder(context, browser);
              },
            ),
            ListTile(
              leading: const Icon(Icons.note_add_rounded),
              title: Text(l10n.newEmptyFileMenu),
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
    final l10n = context.l10n;
    final name = await _promptTextDialog(
      context,
      title: l10n.createFolderTitle,
      hint: l10n.folderNameHint,
      confirmLabel: l10n.createButton,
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
    final l10n = context.l10n;
    final name = await _promptTextDialog(
      context,
      title: l10n.createFileTitle,
      hint: l10n.fileNameHint,
      confirmLabel: l10n.createButton,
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
    final l10n = context.l10n;
    final newName = await _promptTextDialog(
      context,
      title: l10n.renameTitle,
      initialValue: entry.name,
      confirmLabel: l10n.renameTitle,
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
    final l10n = context.l10n;
    final count = browser.selectedCount;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deletePermanentlyTitle),
        content: Text(l10n.deletePermanentlyMessage(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancelButton),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.deleteButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final targets = browser.selectedEntries.map((e) => e.path).toSet();
    unawaited(HapticFeedback.mediumImpact());
    setState(() => _deletingPaths = targets);

    // Let the collapse/fade delete animation play when animations are enabled.
    if (!MediaQuery.disableAnimationsOf(context)) {
      await Future<void>.delayed(const Duration(milliseconds: 190));
    }
    if (!context.mounted) return;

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
    } finally {
      if (mounted && _deletingPaths.isNotEmpty) {
        setState(() => _deletingPaths = const {});
      }
    }
  }

  Future<void> _promptCompress(
    BuildContext context,
    FolderBrowserController browser,
    TransferController transfer,
  ) async {
    final l10n = context.l10n;
    final defaultName = browser.selectedCount == 1
        ? '${browser.selectedEntries.first.name}.zip'
        : 'archive.zip';
    final name = await _promptTextDialog(
      context,
      title: l10n.compressToZipTitle,
      initialValue: defaultName,
      confirmLabel: l10n.compressButton,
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
      await browser.loadDirectory(null, true);
    }
    if (context.mounted) {
      final msg = transfer.errorMessage ??
          transfer.statusFeedback?.localize(l10n) ??
          transfer.statusMessage;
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
    final l10n = context.l10n;
    final result = await transfer.extractZip(
      sourceVolume: browser.volume,
      zipEntry: zipEntry,
      targetVolume: browser.volume,
      targetDirectoryPath: browser.currentPath,
    );
    if (!context.mounted) return;
    if (result != null) {
      await browser.loadDirectory(null, true);
    }
    if (context.mounted) {
      final msg = transfer.errorMessage ??
          transfer.statusFeedback?.localize(l10n) ??
          transfer.statusMessage;
      if (msg != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
      }
    }
  }

  Future<void> _shareSelected(
    BuildContext context,
    FolderBrowserController browser,
  ) async {
    final l10n = context.l10n;
    final files = browser.selectedEntries.where((e) => !e.isDirectory).toList();
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.selectFilesToShareSnack)),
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
    final l10n = context.l10n;
    return showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: FileIconBadge(entry: entry, size: 36),
              title: Text(
                entry.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(
                entry.isDirectory
                    ? l10n.folderLabel
                    : Formatters.formatBytes(
                        entry.sizeBytes,
                        unavailableLabel: l10n.unavailableLabel,
                      ),
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(l10n.propertiesPreviewMenu),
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
                    browser.loadDirectory(null, true);
                    context
                        .read<StorageOverviewController>()
                        .refresh(silent: true);
                  },
                );
              },
            ),
            if (!isReadOnly)
              ListTile(
                leading: const Icon(Icons.drive_file_rename_outline_rounded),
                title: Text(l10n.renameTitle),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _promptRename(context, browser, entry);
                },
              ),
            if (!isReadOnly)
              ListTile(
                leading: const Icon(Icons.delete_outline_rounded),
                title: Text(l10n.deleteButton),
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
    final l10n = context.l10n;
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
            child: Text(l10n.cancelButton),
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
    final isRtl = context.isRtl;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
        itemCount: crumbs.length,
        separatorBuilder: (_, _) => Transform.flip(
          flipX: isRtl,
          child: const Icon(Icons.chevron_right_rounded, size: 18),
        ),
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
    final l10n = context.l10n;
    return ListTile(
      minTileHeight: 72,
      selected: selected,
      selectedTileColor: theme.colorScheme.primaryContainer.withValues(alpha: 0.4),
      onTap: onTap,
      onLongPress: () {
        HapticFeedback.selectionClick();
        onLongPress();
      },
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
            ? Formatters.formatDateTime(
                entry.modifiedAt,
                unknownLabel: l10n.unknownLabel,
              )
            : '${Formatters.formatBytes(entry.sizeBytes, unavailableLabel: l10n.unavailableLabel)} · '
                '${Formatters.formatDateTime(entry.modifiedAt, unknownLabel: l10n.unknownLabel)}',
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
              tooltip: l10n.moreActionsTooltip,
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
    final l10n = context.l10n;
    return Card(
      color: selected
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.55)
          : null,
      child: AppTapScale(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        onLongPress: () {
          HapticFeedback.selectionClick();
          onLongPress();
        },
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
                  Formatters.formatBytes(
                    entry.sizeBytes,
                    unavailableLabel: l10n.unavailableLabel,
                  ),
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
    super.key,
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
    final l10n = context.l10n;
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
              _BarButton(
                icon: Icons.content_copy_rounded,
                label: l10n.copyAction,
                onTap: onCopy,
              ),
              if (!isReadOnly)
                _BarButton(
                  icon: Icons.content_cut_rounded,
                  label: l10n.moveAction,
                  onTap: onCut,
                ),
              if (!isReadOnly)
                _BarButton(
                  icon: Icons.delete_outline_rounded,
                  label: l10n.deleteButton,
                  onTap: onDelete,
                ),
              if (!isReadOnly)
                _BarButton(
                  icon: Icons.archive_outlined,
                  label: l10n.zipAction,
                  onTap: onCompress,
                ),
              if (!isReadOnly && onRename != null)
                _BarButton(
                  icon: Icons.edit_outlined,
                  label: l10n.renameTitle,
                  onTap: onRename!,
                ),
              _BarButton(
                icon: Icons.share_outlined,
                label: l10n.shareAction,
                onTap: onShare,
              ),
              if (onDetails != null)
                _BarButton(
                  icon: Icons.info_outline_rounded,
                  label: l10n.detailsAction,
                  onTap: onDetails!,
                ),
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
    return AppTapScale(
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
