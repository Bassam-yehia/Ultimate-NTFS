import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../core/l10n/l10n_extensions.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/file_icon_badge.dart';
import '../../core/widgets/motion_widgets.dart';
import '../../core/widgets/state_views.dart';
import '../../storage/domain/file_entry.dart';
import '../../storage/domain/transfer_models.dart';
import '../../storage/services/favorites_recent_service.dart';
import '../../storage/services/storage_repository.dart';
import '../home/storage_overview_controller.dart';
import '../preview/file_preview_sheet.dart';
import '../transfer/transfer_controller.dart';

enum CategoryQueryMode {
  standardCategory,
  largeFiles,
  favorites,
  recentlyModified,
}

class CategoryFilesScreen extends StatefulWidget {
  final String title;
  final FileCategory category;
  final CategoryQueryMode mode;

  const CategoryFilesScreen({
    super.key,
    required this.title,
    required this.category,
    this.mode = CategoryQueryMode.standardCategory,
  });

  @override
  State<CategoryFilesScreen> createState() => _CategoryFilesScreenState();
}

class _CategoryFilesScreenState extends State<CategoryFilesScreen> {
  bool _loading = true;
  String? _error;
  List<FileEntry> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final overview = context.read<StorageOverviewController>();
      final prefs = context.read<UserStoragePreferences>();
      if (widget.mode == CategoryQueryMode.favorites) {
        _items = prefs.favorites
            .map(
              (f) => FileEntry(
                id: f.key,
                volumeId: f.volumeId,
                path: f.path,
                name: f.name,
                isDirectory: f.isDirectory,
                sizeBytes: 0,
                modifiedAt: f.addedAt,
              ),
            )
            .toList();
      } else if (widget.mode == CategoryQueryMode.largeFiles) {
        _items = await overview.loadCategoryEntries(
          FileCategory.recent,
          largeFileMinBytes: prefs.largeFileThresholdBytes,
          largeFilesOnly: true,
        );
      } else {
        final queried = await overview.loadCategoryEntries(widget.category);
        if (widget.category == FileCategory.recent &&
            prefs.recentEntries.isNotEmpty) {
          final seen = <String>{};
          final combined = <FileEntry>[];
          for (final item in [...prefs.recentEntries, ...queried]) {
            if (seen.add('${item.volumeId}:${item.path}')) {
              combined.add(item);
            }
          }
          _items = combined;
        } else {
          _items = queried;
        }
      }
    } catch (e) {
      _error = e.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final overview = context.watch<StorageOverviewController>();
    final transfer = context.read<TransferController>();
    final l10n = context.l10n;

    final Widget bodyContent;
    if (_loading) {
      bodyContent = const LoadingListPlaceholder(key: ValueKey('cat_loading'));
    } else if (_error != null) {
      bodyContent = ErrorStateView(
        key: const ValueKey('cat_error'),
        message: _error!,
        onRetry: _load,
      );
    } else if (_items.isEmpty) {
      bodyContent = EmptyStateView(
        key: const ValueKey('cat_empty'),
        icon: Icons.folder_copy_outlined,
        title: l10n.noItemsInCategoryTitle(widget.title),
        message: l10n.categoryEmptyMessage,
      );
    } else {
      bodyContent = AnimationLimiter(
        key: const ValueKey('cat_list'),
        child: ListView.builder(
          itemCount: _items.length,
          itemExtent: 72,
          itemBuilder: (context, index) {
            final entry = _items[index];
            final vol = overview.volumeById(entry.volumeId);
            return AppStaggeredItem.list(
              index: index,
              child: ListTile(
                leading: FileIconBadge(entry: entry),
                title: Text(
                  entry.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  entry.isDirectory
                      ? entry.path
                      : '${Formatters.formatBytes(entry.sizeBytes, unavailableLabel: l10n.unavailableLabel)} · '
                          '${Formatters.formatDateTime(entry.modifiedAt, unknownLabel: l10n.unknownLabel)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: IconButton(
                  tooltip: l10n.copyToAnotherDriveTooltip,
                  icon: const Icon(Icons.content_copy_rounded),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    transfer.setClipboard(
                      operation: ClipboardOperation.copy,
                      sourceVolumeId: entry.volumeId,
                      entries: [entry],
                    );
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(l10n.copiedItemReadySnack(entry.name)),
                      ),
                    );
                  },
                ),
                onTap: () async {
                  if (vol != null) {
                    await showEntryDetailsSheet(
                      context: context,
                      volume: vol,
                      entry: entry,
                    );
                  } else {
                    await context.read<StorageRepository>().openExternal(entry);
                  }
                },
              ),
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          IconButton(
            tooltip: l10n.refreshTooltip,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 240),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        child: bodyContent,
      ),
    );
  }
}
