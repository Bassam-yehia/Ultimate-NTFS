import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/errors/storage_exception.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/ntfs_health_sheet.dart';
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

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: overview.refresh,
        child: CustomScrollView(
          slivers: [
            SliverAppBar.large(
              title: const Text('Ultimate NTFS'),
              actions: [
                IconButton(
                  tooltip: 'Refresh storage',
                  icon: const Icon(Icons.refresh_rounded),
                  onPressed: overview.refresh,
                ),
                IconButton(
                  tooltip: 'Settings & Diagnostics',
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
                    title: 'Storage',
                    trailing: TextButton.icon(
                      onPressed: overview.linkSafDirectory,
                      icon: const Icon(Icons.add_link_rounded, size: 18),
                      label: const Text('Link folder'),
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
                  const _SectionHeader(title: 'Categories'),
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
                  const _SectionHeader(title: 'Quick access'),
                  const SizedBox(height: AppSpacing.xs),
                  _QuickAccessCard(
                    favoritesCount: prefs.favorites.length,
                    recentCount: prefs.recentEntries.length,
                    largeThresholdMb: prefs.largeFileThresholdMb,
                    onOpenRecent: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoryFilesScreen(
                          title: 'Recent files',
                          category: FileCategory.recent,
                        ),
                      ),
                    ),
                    onOpenFavorites: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoryFilesScreen(
                          title: 'Favorites',
                          category: FileCategory.recent,
                          mode: CategoryQueryMode.favorites,
                        ),
                      ),
                    ),
                    onOpenLargeFiles: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoryFilesScreen(
                          title: 'Large files',
                          category: FileCategory.recent,
                          mode: CategoryQueryMode.largeFiles,
                        ),
                      ),
                    ),
                    onOpenRecentlyModified: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const CategoryFilesScreen(
                          title: 'Recently modified',
                          category: FileCategory.recent,
                          mode: CategoryQueryMode.recentlyModified,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  _StorageAnalysisCard(volumes: overview.volumes),
                  SizedBox(height: MediaQuery.paddingOf(context).bottom + AppSpacing.xl),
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
    try {
      final mounted = await overview.mountUsbDevice(device.deviceId);
      if (!context.mounted) return;
      if (mounted.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No readable FAT32 or NTFS partitions found on USB drive.'),
          ),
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
                    'All files access needed',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  Text(
                    'Allow access to browse and manage internal storage folders.',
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
              child: const Text('Allow'),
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
                            ? 'UASP-only transport detected (BOT required)'
                            : (isMounting
                                ? 'NTFS — Checking partitions & filesystem health...'
                                : 'Unmounted USB OTG drive (e.g., NTFS) — tap to access'),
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
                  child: isMounting
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Mount'),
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
    if (isLoading && volumes.isEmpty) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.lg),
          child: Center(child: CircularProgressIndicator.adaptive()),
        ),
      );
    }

    if (volumes.isEmpty) {
      return const Card(
        child: ListTile(
          leading: Icon(Icons.sd_storage_outlined),
          title: Text('No storage volumes detected'),
          subtitle: Text(
            'Pull down to refresh or link a folder via Storage Access Framework.',
          ),
        ),
      );
    }

    return Card(
      child: Column(
        children: [
          for (int i = 0; i < volumes.length; i++) ...[
            _StorageVolumeRow(
              volume: volumes[i],
              isEjecting: isEjectingDevice?.call(volumes[i].usbDeviceId) ?? false,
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
    final icon = volume.isUsb
        ? Icons.usb_rounded
        : (volume.isSdCard
            ? Icons.sd_card_rounded
            : Icons.smartphone_rounded);

    final statusLabel = volume.isNtfs
        ? volume.ntfsStatusLabel
        : switch (volume.status) {
            VolumeConnectionStatus.mounted => 'Connected',
            VolumeConnectionStatus.requiresPermission => 'Tap to grant access',
            VolumeConnectionStatus.readOnly => 'Read-Only',
            VolumeConnectionStatus.unsupported => 'Unsupported',
            VolumeConnectionStatus.disconnected => 'Disconnected',
          };

    return InkWell(
      borderRadius: BorderRadius.circular(20),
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
                      '${Formatters.formatBytes(volume.usedBytes)} / '
                      '${Formatters.formatBytes(volume.totalBytes)} · '
                      '${Formatters.formatBytes(volume.freeBytes)} free · $statusLabel',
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
                  if (volume.isNtfs && volume.isReadOnly && onInspectHealth != null) ...[
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: onInspectHealth,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          'View NTFS health & Windows recovery guide (chkdsk /f)',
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
                tooltip: isEjecting ? 'Safely ejecting...' : 'Safely eject USB',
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

  static const _items = [
    (label: 'Images', cat: FileCategory.images, icon: Icons.image_rounded, color: Color(0xFFE53935)),
    (label: 'Videos', cat: FileCategory.videos, icon: Icons.movie_rounded, color: Color(0xFF8E24AA)),
    (label: 'Audio', cat: FileCategory.audio, icon: Icons.audiotrack_rounded, color: Color(0xFF00897B)),
    (label: 'Documents', cat: FileCategory.documents, icon: Icons.description_rounded, color: Color(0xFF1E88E5)),
    (label: 'Downloads', cat: FileCategory.downloads, icon: Icons.download_rounded, color: Color(0xFF039BE5)),
    (label: 'APKs', cat: FileCategory.apks, icon: Icons.android_rounded, color: Color(0xFF43A047)),
    (label: 'Archives', cat: FileCategory.archives, icon: Icons.folder_zip_rounded, color: Color(0xFFFB8C00)),
    (label: 'Recent', cat: FileCategory.recent, icon: Icons.schedule_rounded, color: Color(0xFF546E7A)),
  ];

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final crossAxisCount = constraints.maxWidth >= 600 ? 8 : 4;
            return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _items.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: crossAxisCount,
                mainAxisSpacing: AppSpacing.sm,
                crossAxisSpacing: AppSpacing.xs,
                childAspectRatio: 0.9,
              ),
              itemBuilder: (context, idx) {
                final item = _items[idx];
                return InkWell(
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
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w500,
                            ),
                      ),
                    ],
                  ),
                );
              },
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
    return Card(
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.history_rounded),
            title: const Text('Recent files'),
            trailing: Text('$recentCount cached'),
            onTap: onOpenRecent,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.star_rounded, color: Colors.amber),
            title: const Text('Favorites'),
            trailing: Text('$favoritesCount'),
            onTap: onOpenFavorites,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.data_usage_rounded),
            title: const Text('Large files'),
            trailing: Text('>$largeThresholdMb MB'),
            onTap: onOpenLargeFiles,
          ),
          const Divider(height: 1, indent: 56),
          ListTile(
            leading: const Icon(Icons.edit_calendar_rounded),
            title: const Text('Recently modified'),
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
              'Analyze storage',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '${Formatters.formatBytes(used)} used of ${Formatters.formatBytes(total)} '
              '(${Formatters.formatBytes(free)} available across ${verifiedVolumes.length} mounted volume${verifiedVolumes.length == 1 ? '' : 's'})',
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
