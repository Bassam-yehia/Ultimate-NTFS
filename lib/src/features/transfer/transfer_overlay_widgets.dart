import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/utils/formatters.dart';
import '../../storage/domain/transfer_models.dart';
import 'transfer_controller.dart';

/// Displays active file transfer progress and triggers conflict prompts when needed.
class TransferOverlayListener extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState>? navigatorKey;

  const TransferOverlayListener({
    super.key,
    required this.child,
    this.navigatorKey,
  });

  @override
  State<TransferOverlayListener> createState() =>
      _TransferOverlayListenerState();
}

class _TransferOverlayListenerState extends State<TransferOverlayListener> {
  ConflictPromptRequest? _shownPrompt;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TransferController>();
    final pending = controller.pendingConflict;

    if (pending != null && !identical(pending, _shownPrompt)) {
      _shownPrompt = pending;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        try {
          final navigatorState =
              Navigator.maybeOf(context) ?? widget.navigatorKey?.currentState;
          final dialogContext = Navigator.maybeOf(context) != null
              ? context
              : navigatorState?.overlay?.context;
          if (dialogContext == null || !dialogContext.mounted) {
            controller.respondToConflict(
              const ConflictResolution(action: ConflictAction.cancel),
            );
            return;
          }
          final decision = await _showConflictDialog(dialogContext, pending);
          if (mounted) {
            controller.respondToConflict(
              decision ??
                  const ConflictResolution(action: ConflictAction.cancel),
            );
          }
        } finally {
          _shownPrompt = null;
        }
      });
    }

    return Stack(
      children: [
        widget.child,
        if (controller.activeProgress != null)
          Positioned(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: AppSpacing.md,
            child: SafeArea(
              child: _TransferProgressCard(
                progress: controller.activeProgress!,
                onCancel: controller.cancelActiveTransfer,
              ),
            ),
          ),
      ],
    );
  }

  Future<ConflictResolution?> _showConflictDialog(
    BuildContext context,
    ConflictPromptRequest request,
  ) {
    var applyToAll = false;
    return showDialog<ConflictResolution>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: const Text('File already exists'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '"${request.fileName}" already exists in the destination folder.',
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  if (request.existingTarget != null)
                    Text(
                      'Existing size: ${Formatters.formatBytes(request.existingTarget!.sizeBytes)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (request.incomingBytes != null)
                    Text(
                      'Incoming size: ${Formatters.formatBytes(request.incomingBytes)}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: applyToAll,
                    onChanged: (v) => setState(() => applyToAll = v ?? false),
                    title: const Text('Apply to all remaining conflicts'),
                    controlAffinity: ListTileControlAffinity.leading,
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(
                    ConflictResolution(
                      action: ConflictAction.skip,
                      applyToAll: applyToAll,
                    ),
                  ),
                  child: const Text('Skip'),
                ),
                FilledButton.tonal(
                  onPressed: () => Navigator.of(dialogContext).pop(
                    ConflictResolution(
                      action: ConflictAction.rename,
                      applyToAll: applyToAll,
                    ),
                  ),
                  child: const Text('Keep Both'),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(
                    ConflictResolution(
                      action: ConflictAction.replace,
                      applyToAll: applyToAll,
                    ),
                  ),
                  child: const Text('Replace'),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

class _TransferProgressCard extends StatelessWidget {
  final TransferProgress progress;
  final VoidCallback onCancel;

  const _TransferProgressCard({
    required this.progress,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = switch (progress.operationType) {
      TransferOperationType.copy => 'Copying files',
      TransferOperationType.move => 'Moving files',
      TransferOperationType.compress => 'Compressing ZIP',
      TransferOperationType.extract => 'Extracting ZIP',
    };

    return Material(
      elevation: 6,
      borderRadius: BorderRadius.circular(20),
      color: theme.colorScheme.surfaceContainerHigh,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '$label (${progress.completedItems}/${progress.totalItems})',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onCancel,
                  child: const Text('Cancel'),
                ),
              ],
            ),
            if (progress.currentItemName.isNotEmpty)
              Text(
                progress.currentItemName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            const SizedBox(height: AppSpacing.xs),
            LinearProgressIndicator(value: progress.fraction),
            if (progress.totalBytes > 0) ...[
              const SizedBox(height: AppSpacing.xxs),
              Text(
                '${Formatters.formatBytes(progress.bytesTransferred)} / '
                '${Formatters.formatBytes(progress.totalBytes)}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Persistent clipboard action bar shown when Cut/Copy items are ready to paste.
class ClipboardActionBar extends StatelessWidget {
  final String targetLabel;
  final bool targetIsReadOnly;
  final VoidCallback onPaste;
  final VoidCallback onClear;

  const ClipboardActionBar({
    super.key,
    required this.targetLabel,
    required this.targetIsReadOnly,
    required this.onPaste,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final clipboard = context.watch<TransferController>().clipboard;
    if (clipboard == null || clipboard.isEmpty) return const SizedBox.shrink();

    final verb = clipboard.operation == ClipboardOperation.cut ? 'Move' : 'Copy';
    final count = clipboard.entries.length;
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.sm,
        AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.secondaryContainer,
        border: Border(
          top: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Icon(
              clipboard.operation == ClipboardOperation.cut
                  ? Icons.content_cut_rounded
                  : Icons.content_copy_rounded,
              size: 20,
              color: theme.colorScheme.onSecondaryContainer,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                '$verb $count item${count == 1 ? '' : 's'} to $targetLabel',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSecondaryContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            TextButton(
              onPressed: onClear,
              child: const Text('Cancel'),
            ),
            const SizedBox(width: AppSpacing.xxs),
            FilledButton(
              onPressed: targetIsReadOnly ? null : onPaste,
              child: Text(targetIsReadOnly ? 'Read-Only' : 'Paste here'),
            ),
          ],
        ),
      ),
    );
  }
}
