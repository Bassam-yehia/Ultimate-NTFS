import 'package:flutter/material.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/errors/storage_exception.dart';
import '../../core/l10n/l10n_extensions.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/motion_widgets.dart';
import '../../core/widgets/ntfs_health_sheet.dart';
import '../../core/widgets/state_views.dart';
import '../../storage/data/native_storage_bridge.dart';
import '../../storage/domain/file_entry.dart';
import '../../storage/domain/storage_volume.dart';
import '../../storage/services/favorites_recent_service.dart';
import '../browser/folder_browser_screen.dart';
import '../settings/settings_screen.dart';
import '../transfer/transfer_controller.dart';
import 'category_files_screen.dart';
import 'storage_overview_controller.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<StorageOverviewController>().refresh();
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<StorageOverviewController>().refreshOnResume();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final overview = context.watch<StorageOverviewController>();
    final prefs = context.watch<UserStoragePreferences>();
    final theme = Theme.of(context);
    final l10n = context.l10n;

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: overview.refresh,
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: Text(l10n.appTitle),
              actions: [
                IconButton(
                  tooltip: l10n.refreshStorageTooltip,
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: overview.refresh,
                ),
                IconButton(
                  tooltip: l10n.settingsDiagnosticsTooltip,
                  icon: const Icon(Icons.settings_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                ),
              ],
            ),
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              sliver: SliverList.list(
                children: [
                  if (!overview.permissions.hasAllFilesAccess &&
                      overview.permissions.androidSdkInt >= 30) ...[
                    _PermissionCard(
                      onGrantAllFiles: overview.requestAllFilesAccess,
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  if (overview.unmountedUsbDevices.isNotEmpty) ...[
                    for (final usb in overview.unmountedUsbDevices) ...[
                      _UsbConnectCard(
                        device: usb,
                        warning: overview.warningForUsbDevice(usb.deviceId),
                        isMounting: overview.isMountingDevice(usb.deviceId),
                        onMount: () => _handleUsbMount(context, overview, usb),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                    ],
                  ],
                  _SectionHeader(
                    title: l10n.storageSectionTitle,
                    trailing: TextButton.icon(
                      onPressed: overview.linkSafDirectory,
                      icon: const Icon(Icons.add_link_rounded, size: 18),
                      label: Text(l10n.linkFolderLabel),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  _StorageListCard(
                    volumes: overview.volumes,
                    isLoading: overview.isLoading,
                    isEjectingDevice: overview.isEjectingDevice,
                    onOpenVolume: (vol) => _openVolume(context, overview, vol),
                    onInspectVolumeHealth: (vol) => showNtfsHealthAndRecoverySheet(
                      context: context,
                      volume: vol,
                      onEject: vol.isUsb && vol.usbDeviceId != null
                          ? () => confirmAndSafelyEjectUsb(
                                context: context,
                                volume: vol,
                                overview: overview,
                                transfer: context.read<TransferController>(),
                              )
                          : null,
                    ),
                    onEjectVolume: (vol) => confirmAndSafelyEjectUsb(
                      context: context,
                      volume: vol,
                      overview: overview,
                      transfer: context.read<TransferController>(),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _SectionHeader(title: l10n.categoriesSectionTitle),
                  const SizedBox(height: AppSpacing.xs),
                  _CategoriesGrid(
                    onTapCategory: (label, cat) => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CategoryFilesScreen(
                          title: label,
                          category: cat,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _SectionHeader(title: l10n.quickAccessSectionTitle),
                  const SizedBox(height: AppSpacing.xs),
                  _QuickAccessCard(
                    favoritesCount: prefs.favorites.length,
                    recentCount: prefs.recentEntries.length,
                    largeThresholdMb: prefs.largeFileThresholdMb,
                    onOpenRecent: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CategoryFilesScreen(
                          title: l10n.recentFilesTitle,
                          category: FileCategory.recent,
                        ),
                      ),
                    ),
                    onOpenFavorites: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CategoryFilesScreen(
                          title: l10n.favoritesTitle,
                          category: FileCategory.recent,
                          mode: CategoryQueryMode.favorites,
                        ),
                      ),
                    ),
                    onOpenLargeFiles: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CategoryFilesScreen(
                          title: l10n.largeFilesTitle,
                          category: FileCategory.recent,
                          mode: CategoryQueryMode.largeFiles,
                        ),
                      ),
                    ),
                    onOpenRecentlyModified: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => CategoryFilesScreen(
                          title: l10n.recentlyModifiedTitle,
                          category: FileCategory.recent,
                          mode: CategoryQueryMode.recentlyModified,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _StorageAnalysisCard(volumes: overview.volumes),
                  SizedBox(
                    height: MediaQuery.paddingOf(context).bottom + AppSpacing.xl,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      backgroundColor: theme.scaffoldBackgroundColor,
    );
  }

  Future<void> _openVolume(
    BuildContext context,
    StorageOverviewController overview,
    StorageVolumeInfo volume,
  ) async {
    if (volume.status == VolumeConnectionStatus.requiresPermission &&
        volume.providerKind == StorageProviderKind.saf) {
      final linked = await overview.linkSafForOsVolume(volume);
      if (linked == null || !context.mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FolderBrowserScreen(volume: linked),
        ),
      );
      return;
    }

    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FolderBrowserScreen(volume: volume),
      ),
    );
  }

  Future<void> _handleUsbMount(
    BuildContext context,
    StorageOverviewController overview,
    AttachedUsbHardware device,
  ) async {
    final l10n = context.l10n;
    try {
      final mounted = await overview.mountUsbDevice(device.deviceId);
      if (!context.mounted) return;
      if (mounted.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.noReadablePartitionsSnack)),
        );
        return;
      }
      final first = mounted.first;
      if (first.status == VolumeConnectionStatus.readOnly &&
          first.providerKind == StorageProviderKind.usbNtfs) {
        await showNtfsHealthAndRecoverySheet(
          context: context,
          volume: first,
          onEject: () => confirmAndSafelyEjectUsb(
            context: context,
            volume: first,
            overview: overview,
            transfer: context.read<TransferController>(),
          ),
        );
      }
    } on StorageException catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final VoidCallback onGrantAllFiles;

  const _PermissionCard({required this.onGrantAllFiles});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Card(
      color: theme.colorScheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Icon(
              Icons.folder_shared_rounded,
              color: theme.colorScheme.onPrimaryContainer,
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.allFilesAccessNeeded,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    l10n.allFilesAccessMessage,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.xs),
            FilledButton(
              onPressed: onGrantAllFiles,
              child: Text(l10n.allowButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _UsbConnectCard extends StatelessWidget {
  final AttachedUsbHardware device;
  final String? warning;
  final bool isMounting;
  final VoidCallback onMount;

  const _UsbConnectCard({
    required this.device,
    required this.warning,
    this.isMounting = false,
    required this.onMount,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Card(
      color: theme.colorScheme.secondaryContainer,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.usb_rounded,
                  color: theme.colorScheme.onSecondaryContainer,
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.productName,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                      Text(
                        device.hasUaspOnlyInterface
                            ? l10n.usbUaspOnlyWarning
                            : (isMounting
                                ? l10n.usbCheckingPartitions
                                : l10n.usbUnmountedHint),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: (device.hasUaspOnlyInterface || isMounting)
                      ? null
                      : onMount,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 180),
                    child: isMounting
                        ? const SizedBox(
                            key: ValueKey('usb_mounting_spinner'),
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(
                            l10n.mountButton,
                            key: const ValueKey('usb_mount_text'),
                          ),
                  ),
                ),
              ],
            ),
            if (warning != null) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                warning!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StorageListCard extends StatelessWidget {
  final List<StorageVolumeInfo> volumes;
  final bool isLoading;
  final bool Function(int? deviceId)? isEjectingDevice;
  final ValueChanged<StorageVolumeInfo> onOpenVolume;
  final ValueChanged<StorageVolumeInfo>? onInspectVolumeHealth;
  final ValueChanged<StorageVolumeInfo> onEjectVolume;

  const _StorageListCard({
    required this.volumes,
    required this.isLoading,
    this.isEjectingDevice,
    required this.onOpenVolume,
    this.onInspectVolumeHealth,
    required this.onEjectVolume,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final Widget content;

    if (isLoading && volumes.isEmpty) {
      content = const StorageVolumeShimmerCard(
        key: ValueKey('storage_loading_shimmer'),
      );
    } else if (volumes.isEmpty) {
      content = Card(
        key: const ValueKey('storage_empty_card'),
        child: ListTile(
          leading: const Icon(Icons.sd_storage_outlined),
          title: Text(l10n.noStorageDetectedTitle),
          subtitle: Text(l10n.noStorageDetectedSubtitle),
        ),
      );
    } else {
      content = Card(
        key: const ValueKey('storage_populated_card'),
        child: Column(
          children: [
            for (int i = 0; i < volumes.length; i++) ...[
              _StorageVolumeRow(
                volume: volumes[i],
                isEjecting:
                    isEjectingDevice?.call(volumes[i].usbDeviceId) ?? false,
                onTap: () => onOpenVolume(volumes[i]),
                onInspectHealth: volumes[i].isNtfs && onInspectVolumeHealth != null
                    ? () => onInspectVolumeHealth!(volumes[i])
                    : null,
                onEject: volumes[i].isUsb && volumes[i].usbDeviceId != null
                    ? () => onEjectVolume(volumes[i])
                    : null,
              ),
              if (i < volumes.length - 1) const Divider(height: 1, indent: 68),
            ],
          ],
        ),
      );
    }

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 240),
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: content,
    );
  }
}

class _StorageVolumeRow extends StatelessWidget {
  final StorageVolumeInfo volume;
  final bool isEjecting;
  final VoidCallback onTap;
  final VoidCallback? onInspectHealth;
  final VoidCallback? onEject;

  const _StorageVolumeRow({
    required this.volume,
    this.isEjecting = false,
    required this.onTap,
    this.onInspectHealth,
    this.onEject,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final icon = volume.isUsb
        ? Icons.usb_rounded
        : (volume.isSdCard
            ? Icons.sd_card_rounded
            : Icons.smartphone_rounded);

    final statusLabel = volume.localizedConnectionStatus(l10n);

    return AppTapScale(
      borderRadius: BorderRadius.circular(20),
      pressedScale: 0.985,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: theme.colorScheme.primaryContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(icon, color: theme.colorScheme.primary),
            ),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          volume.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          volume.filesystemFormat,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  if (volume.hasVerifiedCapacity) ...[
                    Text(
                      l10n.volumeCapacityStatus(
                        Formatters.formatBytes(
                          volume.usedBytes,
                          unavailableLabel: l10n.unavailableLabel,
                        ),
                        Formatters.formatBytes(
                          volume.totalBytes,
                          unavailableLabel: l10n.unavailableLabel,
                        ),
                        Formatters.formatBytes(
                          volume.freeBytes,
                          unavailableLabel: l10n.unavailableLabel,
                        ),
                        statusLabel,
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: volume.isReadOnly && volume.isNtfs
                            ? theme.colorScheme.error
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: volume.usedRatio,
                        minHeight: 5,
                      ),
                    ),
                  ] else
                    Text(
                      volume.statusMessage ?? statusLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (volume.isNtfs &&
                      volume.isReadOnly &&
                      onInspectHealth != null) ...[
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: onInspectHealth,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          l10n.viewNtfsHealthLink,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (onEject != null)
              IconButton(
                tooltip: isEjecting
                    ? l10n.safelyEjectingTooltip
                    : l10n.safelyEjectUsbTooltip,
                icon: isEjecting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.eject_rounded),
                onPressed: isEjecting ? null : onEject,
              ),
          ],
        ),
      ),
    );
  }
}

class _CategoriesGrid extends StatelessWidget {
  final void Function(String label, FileCategory category) onTapCategory;

  const _CategoriesGrid({required this.onTapCategory});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final items = [
      (label: l10n.categoryImages, cat: FileCategory.images, icon: Icons.image_rounded, color: const Color(0xFFE53935)),
      (label: l10n.categoryVideos, cat: FileCategory.videos, icon: Icons.movie_rounded, color: const Color(0xFF8E24AA)),
      (label: l10n.categoryAudio, cat: FileCategory.audio, icon: Icons.audiotrack_rounded, color: const Color(0xFF00897B)),
      (label: l10n.categoryDocuments, cat: FileCategory.documents, icon: Icons.description_rounded, color: const Color(0xFF1E88E5)),
      (label: l10n.categoryDownloads, cat: FileCategory.downloads, icon: Icons.download_rounded, color: const Color(0xFF039BE5)),
      (label: l10n.categoryApks, cat: FileCategory.apks, icon: Icons.android_rounded, color: const Color(0xFF43A047)),
      (label: l10n.categoryArchives, cat: FileCategory.archives, icon: Icons.folder_zip_rounded, color: const Color(0xFFFB8C00)),
      (label: l10n.categoryRecent, cat: FileCategory.recent, icon: Icons.schedule_rounded, color: const Color(0xFF546E7A)),
    ];

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 600 ? 8 : 4;
            return AnimationLimiter(
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: items.length,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: crossAxisCount,
                  mainAxisSpacing: AppSpacing.sm,
                  crossAxisSpacing: AppSpacing.xs,
                  childAspectRatio: 0.9,
                ),
                itemBuilder: (context, idx) {
                  final item = items[idx];
                  return AppStaggeredItem.grid(
                    index: idx,
                    columnCount: crossAxisCount,
                    child: AppTapScale(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => onTapCategory(item.label, item.cat),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: item.color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(item.icon, color: item.color),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(fontWeight: FontWeight.w500),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _QuickAccessCard extends StatelessWidget {
  final int favoritesCount;
  final int recentCount;
  final int largeThresholdMb;
  final VoidCallback onOpenRecent;
  final VoidCallback onOpenFavorites;
  final VoidCallback onOpenLargeFiles;
  final VoidCallback onOpenRecentlyModified;

  const _QuickAccessCard({
    required this.favoritesCount,
    required this.recentCount,
    required this.largeThresholdMb,
    required this.onOpenRecent,
    required this.onOpenFavorites,
    required this.onOpenLargeFiles,
    required this.onOpenRecentlyModified,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.history_rounded),
            title: Text(l10n.recentFilesTitle),
            trailing: Text(l10n.recentCountCached(recentCount)),
            onTap: onOpenRecent,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.star_rounded, color: Colors.amber),
            title: Text(l10n.favoritesTitle),
            trailing: Text('$favoritesCount'),
            onTap: onOpenFavorites,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.data_usage_rounded),
            title: Text(l10n.largeFilesTitle),
            trailing: Text(l10n.largeThresholdLabel(largeThresholdMb)),
            onTap: onOpenLargeFiles,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.edit_calendar_rounded),
            title: Text(l10n.recentlyModifiedTitle),
            onTap: onOpenRecentlyModified,
          ),
        ],
      ),
    );
  }
}

class _StorageAnalysisCard extends StatelessWidget {
  final List<StorageVolumeInfo> volumes;

  const _StorageAnalysisCard({required this.volumes});

  @override
  Widget build(BuildContext context) {
    final verifiedVolumes = volumes.where((v) => v.hasVerifiedCapacity).toList();
    if (verifiedVolumes.isEmpty) {
      return const SizedBox.shrink();
    }
    final l10n = context.l10n;
    final total = verifiedVolumes.fold<int>(0, (s, v) => s + (v.totalBytes ?? 0));
    final used = verifiedVolumes.fold<int>(0, (s, v) => s + (v.usedBytes ?? 0));
    final free = verifiedVolumes.fold<int>(0, (s, v) => s + (v.freeBytes ?? 0));

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.analyzeStorageTitle,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              l10n.analyzeStorageSummary(
                Formatters.formatBytes(
                  used,
                  unavailableLabel: l10n.unavailableLabel,
                ),
                Formatters.formatBytes(
                  total,
                  unavailableLabel: l10n.unavailableLabel,
                ),
                Formatters.formatBytes(
                  free,
                  unavailableLabel: l10n.unavailableLabel,
                ),
                verifiedVolumes.length,
              ),
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: total > 0 ? (used / total).clamp(0.0, 1.0) : 0,
                minHeight: 8,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
