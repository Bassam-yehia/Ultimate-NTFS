import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/l10n/l10n_extensions.dart';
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
      final l10n = context.l10n;
      unawaited(HapticFeedback.lightImpact());
      setState(() {
        _currentEntry = updated;
        _textPreview = _editCtrl.text;
        _isEditing = false;
      });
      widget.onFileSaved?.call();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            l10n.savedFileToDriveSnack(
              _currentEntry.name,
              Formatters.formatBytes(
                updated.sizeBytes,
                unavailableLabel: l10n.unavailableLabel,
              ),
              widget.volume.filesystemFormat,
            ),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        final l10n = context.l10n;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.saveFailedSnack(e.toString()))),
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
        final l10n = context.l10n;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.couldNotCalculateSizeSnack(e.toString()))),
        );
      }
    } finally {
      if (mounted) setState(() => _calculatingSize = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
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
                  tooltip: isFav
                      ? l10n.removeFromFavoritesTooltip
                      : l10n.addToFavoritesTooltip,
                  icon: Icon(
                    isFav ? Icons.star_rounded : Icons.star_outline_rounded,
                    color: isFav ? Colors.amber : null,
                  ),
                  onPressed: () {
                    HapticFeedback.selectionClick();
                    favService.toggleFavorite(_currentEntry);
                  },
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: _loadingPreview
                  ? const Padding(
                      key: ValueKey('preview_loading'),
                      padding: EdgeInsets.symmetric(vertical: AppSpacing.md),
                      child: Center(child: CircularProgressIndicator.adaptive()),
                    )
                  : _imageBytes != null
                      ? ClipRRect(
                          key: const ValueKey('preview_image'),
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(
                            _imageBytes!,
                            height: 220,
                            fit: BoxFit.contain,
                            cacheWidth: 900,
                          ),
                        )
                      : _isEditing
                          ? Column(
                              key: const ValueKey('preview_editor'),
                              children: [
                                TextField(
                                  controller: _editCtrl,
                                  maxLines: 10,
                                  minLines: 6,
                                  textDirection: TextDirection.ltr,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontFamily: 'monospace',
                                  ),
                                  decoration: InputDecoration(
                                    border: const OutlineInputBorder(),
                                    labelText: l10n.editFileContentsLabel,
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
                                                _editCtrl.text =
                                                    _textPreview ?? '';
                                                _isEditing = false;
                                              });
                                            },
                                      child: Text(l10n.cancelButton),
                                    ),
                                    const SizedBox(width: AppSpacing.xs),
                                    FilledButton.icon(
                                      onPressed:
                                          _isSaving ? null : _saveEditedText,
                                      icon: _isSaving
                                          ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.save_rounded),
                                      label: Text(
                                        _isSaving
                                            ? l10n.savingLabel
                                            : l10n.saveToDriveLabel,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            )
                          : _textPreview != null
                              ? Container(
                                  key: const ValueKey('preview_text'),
                                  constraints:
                                      const BoxConstraints(maxHeight: 220),
                                  padding: const EdgeInsets.all(AppSpacing.sm),
                                  decoration: BoxDecoration(
                                    color:
                                        theme.colorScheme.surfaceContainerHighest,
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
                              : _previewError != null
                                  ? Text(
                                      l10n.previewUnavailable(_previewError!),
                                      key: const ValueKey('preview_error'),
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: theme.colorScheme.error,
                                      ),
                                    )
                                  : const SizedBox.shrink(),
            ),
            const SizedBox(height: AppSpacing.md),
            _MetadataRow(
              label: l10n.metadataStorageLabel,
              value: '${widget.volume.label} (${widget.volume.filesystemFormat})',
            ),
            _MetadataRow(
              label: l10n.metadataPathLabel,
              value: _currentEntry.path,
            ),
            _MetadataRow(
              label: l10n.metadataTypeLabel,
              value: _currentEntry.isDirectory
                  ? l10n.folderLabel
                  : (_currentEntry.extension.isEmpty
                      ? l10n.metadataGenericFileType
                      : l10n.metadataExtFileType(
                          _currentEntry.extension.toUpperCase(),
                        )),
            ),
            _MetadataRow(
              label: l10n.metadataSizeLabel,
              value: _currentEntry.isDirectory
                  ? (_calculatedFolderBytes != null
                      ? l10n.metadataSizeBytes(
                          Formatters.formatBytes(
                            _calculatedFolderBytes,
                            unavailableLabel: l10n.unavailableLabel,
                          ),
                          _calculatedFolderBytes!,
                        )
                      : l10n.metadataTapCalculate)
                  : l10n.metadataSizeBytes(
                      Formatters.formatBytes(
                        _currentEntry.sizeBytes,
                        unavailableLabel: l10n.unavailableLabel,
                      ),
                      _currentEntry.sizeBytes,
                    ),
            ),
            _MetadataRow(
              label: l10n.metadataModifiedLabel,
              value: Formatters.formatDateTime(
                _currentEntry.modifiedAt,
                unknownLabel: l10n.unknownLabel,
              ),
            ),
            _MetadataRow(
              label: l10n.metadataAccessLabel,
              value: widget.volume.isReadOnly || _currentEntry.isReadOnly
                  ? l10n.metadataAccessReadOnly
                  : l10n.metadataAccessReadWrite,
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
                    label: Text(l10n.editFileButton),
                  ),
                if (_currentEntry.isDirectory)
                  FilledButton.tonalIcon(
                    onPressed: _calculatingSize ? null : _calculateFolderSize,
                    icon: const Icon(Icons.calculate_outlined),
                    label: Text(
                      _calculatingSize
                          ? l10n.calculatingLabel
                          : l10n.calculateSizeButton,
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
                    label: Text(l10n.openWithButton),
                  ),
                if (!_currentEntry.isDirectory)
                  FilledButton.tonalIcon(
                    onPressed: () async {
                      Navigator.of(context).pop();
                      await repo.shareEntries([_currentEntry]);
                    },
                    icon: const Icon(Icons.share_rounded),
                    label: Text(l10n.shareAction),
                  ),
                if (_currentEntry.isZipArchive && widget.onExtractZip != null)
                  FilledButton.tonalIcon(
                    onPressed: () {
                      Navigator.of(context).pop();
                      widget.onExtractZip!();
                    },
                    icon: const Icon(Icons.unarchive_rounded),
                    label: Text(l10n.extractZipButton),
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
