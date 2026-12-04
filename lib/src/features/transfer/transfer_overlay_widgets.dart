import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/l10n/l10n_extensions.dart';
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
        PositionedDirectional(
          start: AppSpacing.md,
          end: AppSpacing.md,
          bottom: AppSpacing.md,
          child: SafeArea(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, anim) => SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 0.25),
                  end: Offset.zero,
                ).animate(anim),
                child: FadeTransition(opacity: anim, child: child),
              ),
              child: controller.activeProgress != null
                  ? _TransferProgressCard(
                      key: const ValueKey('transfer_progress_card'),
                      progress: controller.activeProgress!,
                      onCancel: controller.cancelActiveTransfer,
                    )
                  : const SizedBox.shrink(
                      key: ValueKey('transfer_progress_empty'),
                    ),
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
    final l10n = context.l10n;
    return showDialog<ConflictResolution>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(l10n.fileExistsTitle),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.fileExistsMessage(request.fileName)),
                  const SizedBox(height: AppSpacing.sm),
                  if (request.existingTarget != null)
                    Text(
                      l10n.existingSizeLabel(
                        Formatters.formatBytes(
                          request.existingTarget!.sizeBytes,
                          unavailableLabel: l10n.unavailableLabel,
                        ),
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  if (request.incomingBytes != null)
                    Text(
                      l10n.incomingSizeLabel(
                        Formatters.formatBytes(
                          request.incomingBytes,
                          unavailableLabel: l10n.unavailableLabel,
                        ),
                      ),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  const SizedBox(height: AppSpacing.sm),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: applyToAll,
                    onChanged: (v) => setState(() => applyToAll = v ?? false),
                    title: Text(l10n.applyToAllConflictsLabel),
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
                  child: Text(l10n.skipButton),
                ),
                FilledButton.tonal(
                  onPressed: () => Navigator.of(dialogContext).pop(
                    ConflictResolution(
                      action: ConflictAction.rename,
                      applyToAll: applyToAll,
                    ),
                  ),
                  child: Text(l10n.keepBothButton),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(dialogContext).pop(
                    ConflictResolution(
                      action: ConflictAction.replace,
                      applyToAll: applyToAll,
                    ),
                  ),
                  child: Text(l10n.replaceButton),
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
    super.key,
    required this.progress,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final label = switch (progress.operationType) {
      TransferOperationType.copy => l10n.copyingFilesLabel,
      TransferOperationType.move => l10n.movingFilesLabel,
      TransferOperationType.compress => l10n.compressingZipLabel,
      TransferOperationType.extract => l10n.extractingZipLabel,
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
                  child: Text(l10n.cancelButton),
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
                '${Formatters.formatBytes(progress.bytesTransferred, unavailableLabel: l10n.unavailableLabel)} / '
                '${Formatters.formatBytes(progress.totalBytes, unavailableLabel: l10n.unavailableLabel)}',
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

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      child: (clipboard == null || clipboard.isEmpty)
          ? const SizedBox.shrink()
          : _ClipboardContent(
              clipboard: clipboard,
              targetLabel: targetLabel,
              targetIsReadOnly: targetIsReadOnly,
              onPaste: onPaste,
              onClear: onClear,
            ),
    );
  }
}

class _ClipboardContent extends StatelessWidget {
  final ClipboardState clipboard;
  final String targetLabel;
  final bool targetIsReadOnly;
  final VoidCallback onPaste;
  final VoidCallback onClear;

  const _ClipboardContent({
    required this.clipboard,
    required this.targetLabel,
    required this.targetIsReadOnly,
    required this.onPaste,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final count = clipboard.entries.length;
    final statusText = clipboard.operation == ClipboardOperation.cut
        ? context.l10n.clipboardMoveStatus(count, targetLabel)
        : context.l10n.clipboardCopyStatus(count, targetLabel);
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
                statusText,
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
              child: Text(context.l10n.cancelButton),
            ),
            const SizedBox(width: AppSpacing.xxs),
            FilledButton(
              onPressed: targetIsReadOnly ? null : onPaste,
              child: Text(
                targetIsReadOnly
                    ? context.l10n.readOnlyButton
                    : context.l10n.pasteHereButton,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
