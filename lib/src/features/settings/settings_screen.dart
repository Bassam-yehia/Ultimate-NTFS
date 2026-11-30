import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/constants/app_spacing.dart';
import '../../storage/services/favorites_recent_service.dart';
import '../home/storage_overview_controller.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final themeController = context.watch<ThemeController>();
    final prefs = context.watch<UserStoragePreferences>();
    final overview = context.watch<StorageOverviewController>();
    final perms = overview.permissions;

    return Scaffold(
      appBar: AppBar(title: const Text('Settings & Storage Diagnostics')),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          Text(
            'Appearance',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Theme', style: theme.textTheme.titleMedium),
                  const SizedBox(height: AppSpacing.sm),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: Text('System'),
                        icon: Icon(Icons.brightness_auto_rounded),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: Text('Light'),
                        icon: Icon(Icons.light_mode_rounded),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: Text('Dark'),
                        icon: Icon(Icons.dark_mode_rounded),
                      ),
                    ],
                    selected: {themeController.themeMode},
                    onSelectionChanged: (selection) {
                      final selected = selection.first;
                      themeController.setThemeMode(selected);
                      prefs.setThemeModeName(selected.name);
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'File Browsing',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Card(
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: const Text('Show hidden files'),
                  subtitle: const Text('Display files and folders starting with "."'),
                  value: prefs.showHiddenFiles,
                  onChanged: (v) => prefs.setShowHiddenFiles(v),
                ),
                const Divider(height: 1),
                ListTile(
                  title: const Text('Large file threshold'),
                  subtitle: Text(
                    'Highlight files larger than ${prefs.largeFileThresholdMb} MB',
                  ),
                  trailing: DropdownButton<int>(
                    value: prefs.largeFileThresholdMb,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 20, child: Text('20 MB')),
                      DropdownMenuItem(value: 50, child: Text('50 MB')),
                      DropdownMenuItem(value: 100, child: Text('100 MB')),
                      DropdownMenuItem(value: 500, child: Text('500 MB')),
                    ],
                    onChanged: (val) {
                      if (val != null) prefs.setLargeFileThresholdMb(val);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            'Android Permissions & USB Host Status',
            style: theme.textTheme.titleSmall?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    perms.hasAllFilesAccess
                        ? Icons.verified_user_rounded
                        : Icons.shield_outlined,
                  ),
                  title: const Text('All Files Access (Internal Storage)'),
                  subtitle: Text(
                    perms.hasAllFilesAccess
                        ? 'Granted'
                        : 'Not granted — required for full internal folder management',
                  ),
                  trailing: perms.hasAllFilesAccess
                      ? null
                      : TextButton(
                          onPressed: overview.requestAllFilesAccess,
                          child: const Text('Grant'),
                        ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    perms.supportsUsbHost
                        ? Icons.usb_rounded
                        : Icons.usb_off_rounded,
                  ),
                  title: const Text('Android USB Host OTG Support'),
                  subtitle: Text(
                    perms.supportsUsbHost
                        ? 'Hardware supports USB OTG Mass Storage (BOT)'
                        : 'Not detected by current environment',
                  ),
                ),
                const Divider(height: 1),
                const ListTile(
                  leading: Icon(Icons.storage_rounded),
                  title: Text('NTFS & FAT32 Storage Engines'),
                  subtitle: Text(
                    'OS-mounted drives use Android SAF; unmounted USB OTG drives '
                    'use libaums (Apache-2.0) for FAT32 and libntfs-3g (GPL-2.0+) for NTFS.',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
