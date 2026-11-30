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
import '../transfer/transfer_controller.dart';

/// Shows file/folder metadata, folder size calculation, and lightweight built-in previews & editing.
Future<void> showEntryDetailsSheet({
  required BuildContext context,
  required StorageVolumeInfo volume,
  required FileEntry entry,
  VoidCallback? onExtractZip,
  VoidCallback? onFileSaved,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _EntryDetailsSheet(
      volume: volume,
      entry: entry,
      onExtractZip: onExtractZip,
      onFileSaved: onFileSaved,
    ),
  );
}

class _EntryDetailsSheet extends StatefulWidget {
  final StorageVolumeInfo volume;
  final FileEntry entry;
  final VoidCallback? onExtractZip;
  final VoidCallback? onFileSaved;

  const _EntryDetailsSheet({
    required this.volume,
    required this.entry,
    this.onExtractZip,
    this.onFileSaved,
  });

  @override
  State<_EntryDetailsSheet> createState() => _EntryDetailsSheetState();
}

class _EntryDetailsSheetState extends State<_EntryDetailsSheet> {
  late FileEntry _currentEntry;
  int? _calculatedFolderBytes;
  bool _calculatingSize = false;
  Uint8List? _imageBytes;
  String? _textPreview;
  String? _previewError;
  bool _loadingPreview = false;
  bool _isEditing = false;
  bool _isSaving = false;
  final TextEditingController _editCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentEntry = widget.entry;
    if (!_currentEntry.isDirectory &&
        (_currentEntry.isImage || _currentEntry.isTextPreviewable)) {
      _loadPreview();
    }
  }

  @override
  void dispose() {
    _editCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadPreview() async {
    if (_currentEntry.sizeBytes > 12 * 1024 * 1024) return;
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
        _currentEntry.path,
      )) {
        chunks.addAll(chunk);
        if (chunks.length > 12 * 1024 * 1024) break;
      }
      final data = Uint8List.fromList(chunks);
      if (!mounted) return;
      if (_currentEntry.isImage) {
        setState(() => _imageBytes = data);
      } else if (_currentEntry.isTextPreviewable) {
        final decoded = utf8.decode(data, allowMalformed: true);
        setState(() {
          _textPreview = decoded;
          _editCtrl.text = decoded;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _previewError = e.toString());
    } finally {
      if (mounted) setState(() => _loadingPreview = false);
    }
  }

  Future<void> _saveEditedText() async {
    if (_isSaving) return;
    setState(() => _isSaving = true);
    TransferController? transfer;
    try {
      transfer = context.read<TransferController>();
    } catch (_) {
      transfer = null;
    }
    transfer?.beginEditSave();

    try {
      final repo = context.read<StorageRepository>();
      final provider = repo.providerFor(widget.volume);
      final encoded = Uint8List.fromList(utf8.encode(_editCtrl.text));
      final updated = await provider.writeStream(
        widget.volume,
        Formatters.parentPath(_currentEntry.path),
        _currentEntry.name,
        Stream<List<int>>.value(encoded),
        expectedLength: encoded.length,
        overwrite: true,
        modifiedAt: DateTime.now(),
      );
      if (!mounted) return;
      setState(() {
        _currentEntry = updated;
        _textPreview = _editCtrl.text;
        _isEditing = false;
      });
      widget.onFileSaved?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Saved ${_currentEntry.name} (${Formatters.formatBytes(updated.sizeBytes)}) to ${widget.volume.filesystemFormat}.',
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    } finally {
      transfer?.endEditSave();
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _calculateFolderSize() async {
    setState(() => _calculatingSize = true);
    try {
      final repo = context.read<StorageRepository>();
      final bytes = await repo.calculateFolderSize(
        widget.volume,
        _currentEntry.path,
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
    final isFav = favService.isFavorite(widget.volume.id, _currentEntry.path);
    final repo = context.read<StorageRepository>();
    final canEditText = !_currentEntry.isDirectory &&
        _currentEntry.isTextPreviewable &&
        !widget.volume.isReadOnly &&
        !_currentEntry.isReadOnly &&
        _textPreview != null;

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.68,
      minChildSize: 0.4,
      maxChildSize: 0.94,
      builder: (context, scrollController) {
        return ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            MediaQuery.viewInsetsOf(context).bottom + AppSpacing.md,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _currentEntry.name,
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
                  onPressed: () => favService.toggleFavorite(_currentEntry),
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
            else if (_isEditing) ...[
              TextField(
                controller: _editCtrl,
                maxLines: 10,
                minLines: 6,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  labelText: 'Edit file contents',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: _isSaving
                        ? null
                        : () {
                            setState(() {
                              _editCtrl.text = _textPreview ?? '';
                              _isEditing = false;
                            });
                          },
                    child: const Text('Cancel'),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  FilledButton.icon(
                    onPressed: _isSaving ? null : _saveEditedText,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.save_rounded),
                    label: Text(_isSaving ? 'Saving...' : 'Save to Drive'),
                  ),
                ],
              ),
            ]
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
            _MetadataRow(label: 'Path', value: _currentEntry.path),
            _MetadataRow(
              label: 'Type',
              value: _currentEntry.isDirectory
                  ? 'Folder'
                  : (_currentEntry.extension.isEmpty
                      ? 'File'
                      : '${_currentEntry.extension.toUpperCase()} file'),
            ),
            _MetadataRow(
              label: 'Size',
              value: _currentEntry.isDirectory
                  ? (_calculatedFolderBytes != null
                      ? '${Formatters.formatBytes(_calculatedFolderBytes)} ($_calculatedFolderBytes bytes)'
                      : 'Tap Calculate below')
                  : '${Formatters.formatBytes(_currentEntry.sizeBytes)} (${_currentEntry.sizeBytes} bytes)',
            ),
            _MetadataRow(
              label: 'Modified',
              value: Formatters.formatDateTime(_currentEntry.modifiedAt),
            ),
            _MetadataRow(
              label: 'Access',
              value: widget.volume.isReadOnly || _currentEntry.isReadOnly
                  ? 'Read-only'
                  : 'Read / Write',
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                if (canEditText && !_isEditing)
                  FilledButton.icon(
                    onPressed: () => setState(() => _isEditing = true),
                    icon: const Icon(Icons.edit_rounded),
                    label: const Text('Edit File'),
                  ),
                if (_currentEntry.isDirectory)
                  FilledButton.tonalIcon(
                    onPressed: _calculatingSize ? null : _calculateFolderSize,
                    icon: const Icon(Icons.calculate_outlined),
                    label: Text(
                      _calculatingSize ? 'Calculating...' : 'Calculate Size',
                    ),
                  ),
                if (!_currentEntry.isDirectory)
                  FilledButton.icon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await favService.recordRecentAccess(_currentEntry);
                      await repo.openExternal(_currentEntry);
                    },
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Open With'),
                  ),
                if (!_currentEntry.isDirectory)
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await repo.shareEntries([_currentEntry]);
                    },
                    icon: const Icon(Icons.share_rounded),
                    label: const Text('Share'),
                  ),
                if (_currentEntry.isZipArchive && widget.onExtractZip != null)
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
