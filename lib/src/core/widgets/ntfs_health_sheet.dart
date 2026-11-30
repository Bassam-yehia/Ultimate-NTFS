import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../features/home/storage_overview_controller.dart';
import '../../features/transfer/transfer_controller.dart';
import '../../storage/domain/storage_volume.dart';
import '../constants/app_spacing.dart';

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
  if (transfer.hasActiveOperations) {
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Transfer or save in progress'),
        content: const Text(
          'A file transfer or edit save is currently active. Safely wait for it to finish, '
          'or cancel the active transfer before ejecting the USB drive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop('keep'),
            child: const Text('Keep Mounted'),
          ),
          FilledButton(
            onPressed: () {
              transfer.cancelActiveTransfer();
              Navigator.of(ctx).pop('cancelled');
            },
            child: const Text('Cancel Transfer'),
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
    if (!context.mounted) return true;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '"${volume.label}" safely unmounted & cache flushed. Safe to unplug or tap Mount to reconnect.',
        ),
      ),
    );
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Safe eject failed: $e')),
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
    final statusLabel = volume.ntfsStatusLabel;
    final info = _describeHealth(volume);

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
                  'Driver diagnostic: ${volume.diagnosticDetail}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
            if (info.showChkdskCard) ...[
              const SizedBox(height: AppSpacing.md),
              const _CommandRecoveryCard(
                title: 'Windows Filesystem Check (Recommended)',
                steps:
                    'Connect this USB drive to a Windows PC, open Command Prompt (Admin), and run '
                    '(replacing X: with your drive letter), then click "Safely Remove Hardware":',
                command: 'chkdsk X: /f',
              ),
            ],
            if (info.showFastStartupCard) ...[
              const SizedBox(height: AppSpacing.md),
              const _CommandRecoveryCard(
                title: 'Disable Windows Fast Startup / Full Shutdown',
                steps:
                    '1. On Windows: Control Panel -> Power Options -> Choose what the power buttons do -> '
                    'uncheck "Turn on fast startup".\n'
                    '2. Connect the drive, perform a Restart or full shutdown command below, then safely eject:',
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
                    label: const Text('Safely Eject USB'),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                ],
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  _HealthPresentation _describeHealth(StorageVolumeInfo vol) {
    switch (vol.healthState) {
      case NtfsHealthState.healthy:
        if (!vol.isReadOnly) {
          return const _HealthPresentation(
            icon: Icons.verified_rounded,
            isError: false,
            explanation:
                'This NTFS volume passed journal and metadata checks and is mounted with full '
                'Read & Write access. Always use Safely Eject before unplugging the USB cable.',
            showChkdskCard: false,
            showFastStartupCard: false,
          );
        }
        return const _HealthPresentation(
          icon: Icons.lock_outline_rounded,
          isError: false,
          explanation:
              'This NTFS volume is mounted Read-Only. Reading and copying files off the drive works safely.',
          showChkdskCard: false,
          showFastStartupCard: false,
        );
      case NtfsHealthState.dirtyVolume:
        return const _HealthPresentation(
          icon: Icons.warning_amber_rounded,
          isError: true,
          explanation:
              'The NTFS \$Volume dirty bit is set. Because userspace drivers cannot perform full '
              'structural NTFS repair, writes are blocked to prevent data loss. You can safely '
              'read and copy files off this drive now.',
          showChkdskCard: true,
          showFastStartupCard: false,
        );
      case NtfsHealthState.dirtyLogFile:
        return const _HealthPresentation(
          icon: Icons.warning_amber_rounded,
          isError: true,
          explanation:
              'The NTFS \$LogFile journal indicates an improper ejection or unexpected disconnect '
              'without a clean Windows dismount. Mounted Read-Only to avoid corrupting uncommitted '
              'directory or allocation entries.',
          showChkdskCard: true,
          showFastStartupCard: false,
        );
      case NtfsHealthState.windowsFastStartupOrCache:
        return const _HealthPresentation(
          icon: Icons.power_settings_new_rounded,
          isError: true,
          explanation:
              'Windows Hibernation (hiberfil.sys), Fast Startup, or an uncheckpointed Windows NTFS '
              'metadata cache was detected. Writing from Android could conflict with cached Windows state, '
              'so the drive is mounted Read-Only.',
          showChkdskCard: true,
          showFastStartupCard: true,
        );
      case NtfsHealthState.corrupt:
        return const _HealthPresentation(
          icon: Icons.error_outline_rounded,
          isError: true,
          explanation:
              'NTFS filesystem structure errors (\$MFT/\$MFTMirr or \$LogFile inconsistencies) were detected. '
              'Automatic destructive repairs are disabled to protect your data. Copy important files off '
              'in Read-Only mode, then repair the drive on Windows.',
          showChkdskCard: true,
          showFastStartupCard: false,
        );
      case NtfsHealthState.checking:
        return const _HealthPresentation(
          icon: Icons.hourglass_top_rounded,
          isError: false,
          explanation: 'Checking NTFS volume health and partition headers...',
          showChkdskCard: false,
          showFastStartupCard: false,
        );
      case NtfsHealthState.unsupported:
        return const _HealthPresentation(
          icon: Icons.block_rounded,
          isError: true,
          explanation:
              'This NTFS volume is in an unsupported or hardware read-only state and cannot be modified safely.',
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
                    tooltip: 'Copy command',
                    icon: const Icon(Icons.copy_rounded, size: 18),
                    onPressed: () {
                      Clipboard.setData(ClipboardData(text: command));
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Copied "$command"')),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
