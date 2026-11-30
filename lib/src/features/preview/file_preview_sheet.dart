import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../storage/domain/file_entry.dart';
import '../../storage/domain/storage_volume.dart';
import '../../storage/domain/transfer_models.dart';
import '../../storage/services/favorites_recent_service.dart';
import '../../storage/services/storage_repository.dart';

/// Shows file/folder metadata, folder size calculation, and lightweight built-in previews.
Future<void> showEntryDetailsSheet({
  required BuildContext context,
  required StorageVolumeInfo volume,
  required FileEntry entry,
  VoidCallback? onExtractZip,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _EntryDetailsSheet(
      volume: volume,
      entry: entry,
      onExtractZip: onExtractZip,
    ),
  );
}

class _EntryDetailsSheet extends StatefulWidget {
  final StorageVolumeInfo volume;
  final FileEntry entry;
  final VoidCallback? onExtractZip;

  const _EntryDetailsSheet({
    required this.volume,
    required this.entry,
    this.onExtractZip,
  });

  @override
  State<_EntryDetailsSheet> createState() => _EntryDetailsSheetState();
}

class _EntryDetailsSheetState extends State<_EntryDetailsSheet> {
  int? _calculatedFolderBytes;
  bool _calculatingSize = false;
  Uint8List? _imageBytes;
  String? _textPreview;
  String? _previewError;
  bool _loadingPreview = false;

  @override
  void initState() {
    super.initState();
    if (!widget.entry.isDirectory &&
        (widget.entry.isImage || widget.entry.isTextPreviewable)) {
      _loadPreview();
    }
  }

  Future<void> _loadPreview() async {
    if (widget.entry.sizeBytes > 12 * 1024 * 1024) return;
    setState(() {
      _loadingPreview = true;
      _previewError = null;
    });
    try {
      final repo = context.read<StorageRepository>();
      final provider = repo.providerFor(widget.volume);
      final chunks = <int>[];
      await for (final chunk in provider.openReadStream(
        widget.volume,
        widget.entry.path,
      )) {
        chunks.addAll(chunk);
        if (chunks.length > 12 * 1024 * 1024) break;
      }
      final data = Uint8List.fromList(chunks);
      if (!mounted) return;
      if (widget.entry.isImage) {
        setState(() => _imageBytes = data);
      } else if (widget.entry.isTextPreviewable) {
        setState(() => _textPreview = utf8.decode(data, allowMalformed: true));
      }
    } catch (e) {
      if (mounted) setState(() => _previewError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingPreview = false);
    }
  }

  Future<void> _calculateFolderSize() async {
    setState(() => _calculatingSize = true);
    try {
      final repo = context.read<StorageRepository>();
      final bytes = await repo.calculateFolderSize(
        widget.volume,
        widget.entry.path,
        cancelToken: CancellationToken(),
      );
      if (mounted) setState(() => _calculatedFolderBytes = bytes);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not calculate size: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _calculatingSize = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final favService = context.watch<UserStoragePreferences>();
    final isFav = favService.isFavorite(widget.volume.id, widget.entry.path);
    final repo = context.read<StorageRepository>();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.62,
      minChildSize: 0.4,
      maxChildSize: 0.92,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: const EdgeInsets.all(AppSpacing.md),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.entry.name,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: isFav ? 'Remove from Favorites' : 'Add to Favorites',
                  icon: Icon(
                    isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: isFav ? Colors.amber : null,
                  ),
                  onPressed: () => favService.toggleFavorite(widget.entry),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            if (_loadingPreview)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                child: Center(child: CircularProgressIndicator.adaptive()),
              )
            else if (_imageBytes != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: Image.memory(
                  _imageBytes!,
                  height: 220,
                  fit: BoxFit.contain,
                  cacheWidth: 900,
                ),
              )
            else if (_textPreview != null)
              Container(
                constraints: const BoxConstraints(maxHeight: 220),
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    _textPreview!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              )
            else if (_previewError != null)
              Text(
                'Preview unavailable: $_previewError',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            const SizedBox(height: AppSpacing.md),
            _MetadataRow(label: 'Storage', value: '${widget.volume.label} (${widget.volume.filesystemFormat})'),
            _MetadataRow(label: 'Path', value: widget.entry.path),
            _MetadataRow(
              label: 'Type',
              value: widget.entry.isDirectory
                  ? 'Folder'
                  : (widget.entry.extension.isEmpty
                      ? 'File'
                      : '${widget.entry.extension.toUpperCase()} file'),
            ),
            _MetadataRow(
              label: 'Size',
              value: widget.entry.isDirectory
                  ? (_calculatedFolderBytes != null
                      ? '${Formatters.formatBytes(_calculatedFolderBytes)} ($_calculatedFolderBytes bytes)'
                      : 'Tap Calculate below')
                  : '${Formatters.formatBytes(widget.entry.sizeBytes)} (${widget.entry.sizeBytes} bytes)',
            ),
            _MetadataRow(
              label: 'Modified',
              value: Formatters.formatDateTime(widget.entry.modifiedAt),
            ),
            _MetadataRow(
              label: 'Access',
              value: widget.volume.isReadOnly || widget.entry.isReadOnly
                  ? 'Read-only'
                  : 'Read / Write',
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (widget.entry.isDirectory)
                  FilledButton.tonalIcon(
                    onPressed: _calculatingSize ? null : _calculateFolderSize,
                    icon: const Icon(Icons.calculate_outlined),
                    label: Text(
                      _calculatingSize ? 'Calculating...' : 'Calculate Size',
                    ),
                  ),
                if (!widget.entry.isDirectory)
                  FilledButton.icon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await favService.recordRecentAccess(widget.entry);
                      await repo.openExternal(widget.entry);
                    },
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Open With'),
                  ),
                if (!widget.entry.isDirectory)
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await repo.shareEntries([widget.entry]);
                    },
                    icon: const Icon(Icons.share_rounded),
                    label: const Text('Share'),
                  ),
                if (widget.entry.isZipArchive && widget.onExtractZip != null)
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onExtractZip!();
                    },
                    icon: const Icon(Icons.unarchive_rounded),
                    label: const Text('Extract ZIP'),
                  ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _MetadataRow extends StatelessWidget {
  final String label;
  final String value;

  const _MetadataRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs + 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
