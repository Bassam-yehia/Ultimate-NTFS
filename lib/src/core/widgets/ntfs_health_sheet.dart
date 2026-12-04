import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../l10n/app_localizations.dart';
import '../../features/home/storage_overview_controller.dart';
import '../../features/transfer/transfer_controller.dart';
import '../../storage/domain/storage_volume.dart';
import '../constants/app_spacing.dart';
import '../l10n/l10n_extensions.dart';

/// Displays verified NTFS filesystem health diagnostics and actionable Windows recovery steps.
Future<void> showNtfsHealthAndRecoverySheet({
  required BuildContext context,
  required StorageVolumeInfo volume,
  VoidCallback? onEject,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetCtx) => _NtfsHealthSheet(
      volume: volume,
      onEject: onEject == null
          ? null
          : () {
              Navigator.of(sheetCtx).pop();
              onEject();
            },
    ),
  );
}

/// Coordinates transfer-aware safe USB ejection with explicit confirmation only after unmount succeeds.
Future<bool> confirmAndSafelyEjectUsb({
  required BuildContext context,
  required StorageVolumeInfo volume,
  required StorageOverviewController overview,
  required TransferController transfer,
}) async {
  final l10n = context.l10n;
  if (transfer.hasActiveOperations) {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.transferInProgressTitle),
        content: Text(l10n.transferInProgressMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('keep'),
            child: Text(l10n.keepMountedButton),
          ),
          FilledButton(
            onPressed: () {
              transfer.cancelActiveTransfer();
              Navigator.of(ctx).pop('cancelled');
            },
            child: Text(l10n.cancelTransferButton),
          ),
        ],
      ),
    );
    if (!context.mounted) return false;
    if (action != 'cancelled' || transfer.hasActiveOperations) {
      return false;
    }
  }

  try {
    await overview.ejectVolume(volume);
    unawaited(HapticFeedback.lightImpact());
    if (!context.mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.safeEjectSuccessSnack(volume.label))),
    );
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.safeEjectFailedSnack(e.toString()))),
      );
    }
    return false;
  }
}

class _NtfsHealthSheet extends StatelessWidget {
  final StorageVolumeInfo volume;
  final VoidCallback? onEject;

  const _NtfsHealthSheet({
    required this.volume,
    this.onEject,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final statusLabel = volume.localizedNtfsStatus(l10n);
    final info = _describeHealth(volume, l10n);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(info.icon, color: info.accentColor(theme), size: 28),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        volume.label,
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        statusLabel,
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: info.accentColor(theme),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            Text(info.explanation, style: theme.textTheme.bodyMedium),
            if (volume.diagnosticDetail != null &&
                volume.diagnosticDetail!.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.sm),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(AppSpacing.sm),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  l10n.driverDiagnosticLabel(volume.diagnosticDetail!),
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
            if (info.showChkdskCard) ...[
              const SizedBox(height: AppSpacing.md),
              _CommandRecoveryCard(
                title: l10n.windowsChkdskTitle,
                steps: l10n.windowsChkdskSteps,
                command: 'chkdsk X: /f',
              ),
            ],
            if (info.showFastStartupCard) ...[
              const SizedBox(height: AppSpacing.md),
              _CommandRecoveryCard(
                title: l10n.windowsFastStartupTitle,
                steps: l10n.windowsFastStartupSteps,
                command: 'shutdown /s /f /t 0',
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (onEject != null) ...[
                  OutlinedButton.icon(
                    onPressed: onEject,
                    icon: const Icon(Icons.eject_rounded),
                    label: Text(l10n.safelyEjectUsbMenu),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(l10n.closeButton),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  _HealthPresentation _describeHealth(
    StorageVolumeInfo vol,
    AppLocalizations l10n,
  ) {
    switch (vol.healthState) {
      case NtfsHealthState.healthy:
        if (!vol.isReadOnly) {
          return _HealthPresentation(
            icon: Icons.verified_rounded,
            isError: false,
            explanation: l10n.ntfsHealthyRwExplanation,
            showChkdskCard: false,
            showFastStartupCard: false,
          );
        }
        return _HealthPresentation(
          icon: Icons.lock_outline_rounded,
          isError: false,
          explanation: l10n.ntfsHealthyRoExplanation,
          showChkdskCard: false,
          showFastStartupCard: false,
        );
      case NtfsHealthState.dirtyVolume:
        return _HealthPresentation(
          icon: Icons.warning_amber_rounded,
          isError: true,
          explanation: l10n.ntfsDirtyVolumeExplanation,
          showChkdskCard: true,
          showFastStartupCard: false,
        );
      case NtfsHealthState.dirtyLogFile:
        return _HealthPresentation(
          icon: Icons.warning_amber_rounded,
          isError: true,
          explanation: l10n.ntfsDirtyLogExplanation,
          showChkdskCard: true,
          showFastStartupCard: false,
        );
      case NtfsHealthState.windowsFastStartupOrCache:
        return _HealthPresentation(
          icon: Icons.power_settings_new_rounded,
          isError: true,
          explanation: l10n.ntfsFastStartupExplanation,
          showChkdskCard: true,
          showFastStartupCard: true,
        );
      case NtfsHealthState.corrupt:
        return _HealthPresentation(
          icon: Icons.error_outline_rounded,
          isError: true,
          explanation: l10n.ntfsCorruptExplanation,
          showChkdskCard: true,
          showFastStartupCard: false,
        );
      case NtfsHealthState.checking:
        return _HealthPresentation(
          icon: Icons.hourglass_top_rounded,
          isError: false,
          explanation: l10n.ntfsCheckingExplanation,
          showChkdskCard: false,
          showFastStartupCard: false,
        );
      case NtfsHealthState.unsupported:
        return _HealthPresentation(
          icon: Icons.block_rounded,
          isError: true,
          explanation: l10n.ntfsUnsupportedExplanation,
          showChkdskCard: true,
          showFastStartupCard: false,
        );
    }
  }
}

class _HealthPresentation {
  final IconData icon;
  final bool isError;
  final String explanation;
  final bool showChkdskCard;
  final bool showFastStartupCard;

  const _HealthPresentation({
    required this.icon,
    required this.isError,
    required this.explanation,
    required this.showChkdskCard,
    required this.showFastStartupCard,
  });

  Color accentColor(ThemeData theme) =>
      isError ? theme.colorScheme.error : theme.colorScheme.primary;
}

class _CommandRecoveryCard extends StatelessWidget {
  final String title;
  final String steps;
  final String command;

  const _CommandRecoveryCard({
    required this.title,
    required this.steps,
    required this.command,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Card(
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.55),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(steps, style: theme.textTheme.bodySmall),
            const SizedBox(height: AppSpacing.xs),
            Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: Row(
                  children: [
                    Expanded(
                      child: SelectableText(
                        command,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: l10n.copyCommandTooltip,
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: command));
                        HapticFeedback.selectionClick();
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.copiedCommandSnack(command)),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
