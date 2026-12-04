import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../app.dart';
import '../../core/constants/app_spacing.dart';
import '../../core/l10n/l10n_extensions.dart';
import '../../storage/services/favorites_recent_service.dart';
import '../home/storage_overview_controller.dart';
import '../security/app_lock_controller.dart';
import '../security/app_lock_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<AppLockController>().refreshBiometricAvailability();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final themeController = context.watch<ThemeController>();
    final prefs = context.watch<UserStoragePreferences>();
    final overview = context.watch<StorageOverviewController>();
    final lock = context.watch<AppLockController>();
    final perms = overview.permissions;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(AppSpacing.md),
        children: [
          _SectionTitle(l10n.appearanceSection),
          const SizedBox(height: AppSpacing.xs),
          Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.themeLabel, style: theme.textTheme.titleMedium),
                      const SizedBox(height: AppSpacing.sm),
                      SegmentedButton<ThemeMode>(
                        segments: [
                          ButtonSegment(
                            value: ThemeMode.system,
                            label: Text(l10n.themeSystem),
                            icon: const Icon(Icons.brightness_auto_rounded),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            label: Text(l10n.themeLight),
                            icon: const Icon(Icons.light_mode_rounded),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            label: Text(l10n.themeDark),
                            icon: const Icon(Icons.dark_mode_rounded),
                          ),
                        ],
                        selected: {themeController.themeMode},
                        onSelectionChanged: (selection) {
                          HapticFeedback.selectionClick();
                          final selected = selection.first;
                          themeController.setThemeMode(selected);
                          prefs.setThemeModeName(selected.name);
                        },
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: Text(l10n.languageLabel),
                  subtitle: Text(
                    AppSupportedLocales.displayName(prefs.localeCode, l10n),
                  ),
                  trailing: Transform.flip(
                    flipX: context.isRtl,
                    child: const Icon(Icons.chevron_right_rounded),
                  ),
                  onTap: () => _showLanguagePicker(context, prefs),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _SectionTitle(l10n.securityPrivacySection),
          const SizedBox(height: AppSpacing.xs),
          Card(
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  secondary: Icon(
                    lock.isEnabled
                        ? Icons.lock_rounded
                        : Icons.lock_open_rounded,
                  ),
                  title: Text(l10n.appLockTitle),
                  subtitle: Text(
                    !lock.isEnabled
                        ? l10n.appLockDisabledSubtitle
                        : (lock.isBiometricEnabled
                            ? l10n.appLockEnabledBiometricSubtitle
                            : l10n.appLockEnabledSubtitle),
                  ),
                  value: lock.isEnabled,
                  onChanged: (value) => _handleToggleAppLock(context, lock, value),
                ),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: lock.isEnabled
                      ? Column(
                          children: [
                            const Divider(height: 1),
                            SwitchListTile.adaptive(
                              secondary: const Icon(Icons.fingerprint_rounded),
                              title: Text(l10n.fingerprintUnlockTitle),
                              subtitle: Text(
                                lock.biometricAvailable
                                    ? l10n.fingerprintUnlockSubtitle
                                    : l10n.fingerprintUnavailableSubtitle,
                              ),
                              value: lock.isBiometricEnabled,
                              onChanged: lock.biometricAvailable
                                  ? (v) => _handleToggleBiometric(
                                        context,
                                        lock,
                                        v,
                                      )
                                  : null,
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.pin_outlined),
                              title: Text(l10n.changePinTitle),
                              subtitle: Text(l10n.changePinSubtitle),
                              onTap: () => _handleChangePin(context, lock),
                            ),
                            const Divider(height: 1),
                            ListTile(
                              leading: const Icon(Icons.timer_outlined),
                              title: Text(l10n.autoLockTimingTitle),
                              trailing: DropdownButton<int>(
                                value: _normalizeDelay(lock.autoLockDelaySeconds),
                                underline: const SizedBox.shrink(),
                                items: [
                                  DropdownMenuItem(
                                    value: 0,
                                    child: Text(l10n.autoLockImmediate),
                                  ),
                                  DropdownMenuItem(
                                    value: 30,
                                    child: Text(l10n.autoLock30s),
                                  ),
                                  DropdownMenuItem(
                                    value: -1,
                                    child: Text(l10n.autoLockLaunchOnly),
                                  ),
                                ],
                                onChanged: (val) {
                                  if (val != null) {
                                    lock.setAutoLockDelay(val);
                                  }
                                },
                              ),
                            ),
                          ],
                        )
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          _SectionTitle(l10n.fileBrowsingSection),
          const SizedBox(height: AppSpacing.xs),
          Card(
            child: Column(
              children: [
                SwitchListTile.adaptive(
                  title: Text(l10n.showHiddenFilesTitle),
                  subtitle: Text(l10n.showHiddenFilesSubtitle),
                  value: prefs.showHiddenFiles,
                  onChanged: (v) => prefs.setShowHiddenFiles(v),
                ),
                const Divider(height: 1),
                ListTile(
                  title: Text(l10n.largeFileThresholdTitle),
                  subtitle: Text(
                    l10n.largeFileThresholdSubtitle(prefs.largeFileThresholdMb),
                  ),
                  trailing: DropdownButton<int>(
                    value: prefs.largeFileThresholdMb,
                    underline: const SizedBox.shrink(),
                    items: [
                      DropdownMenuItem(value: 20, child: Text(l10n.mbUnit(20))),
                      DropdownMenuItem(value: 50, child: Text(l10n.mbUnit(50))),
                      DropdownMenuItem(
                        value: 100,
                        child: Text(l10n.mbUnit(100)),
                      ),
                      DropdownMenuItem(
                        value: 500,
                        child: Text(l10n.mbUnit(500)),
                      ),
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
          _SectionTitle(l10n.permissionsUsbSection),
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
                  title: Text(l10n.allFilesAccessInternalTitle),
                  subtitle: Text(
                    perms.hasAllFilesAccess
                        ? l10n.grantedLabel
                        : l10n.notGrantedInternalSubtitle,
                  ),
                  trailing: perms.hasAllFilesAccess
                      ? null
                      : TextButton(
                          onPressed: overview.requestAllFilesAccess,
                          child: Text(l10n.grantButton),
                        ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: Icon(
                    perms.supportsUsbHost
                        ? Icons.usb_rounded
                        : Icons.usb_off_rounded,
                  ),
                  title: Text(l10n.usbHostOtgTitle),
                  subtitle: Text(
                    perms.supportsUsbHost
                        ? l10n.usbHostSupportedSubtitle
                        : l10n.usbHostUnsupportedSubtitle,
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.storage_rounded),
                  title: Text(l10n.storageEnginesTitle),
                  subtitle: Text(l10n.storageEnginesSubtitle),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  int _normalizeDelay(int seconds) {
    if (seconds == 0 || seconds == 30 || seconds == -1) return seconds;
    return 0;
  }

  Future<void> _showLanguagePicker(
    BuildContext context,
    UserStoragePreferences prefs,
  ) async {
    final l10n = context.l10n;
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetCtx) {
        final current = prefs.localeCode;
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(
                    l10n.selectLanguageTitle,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                const Divider(height: 1),
                ListTile(
                  leading: const Icon(Icons.phone_android_rounded),
                  title: Text(l10n.languageSystemDefault),
                  trailing: current == null
                      ? Icon(
                          Icons.check_rounded,
                          color: Theme.of(sheetCtx).colorScheme.primary,
                        )
                      : null,
                  onTap: () async {
                    unawaited(HapticFeedback.selectionClick());
                    await prefs.setLocaleCode(null);
                    if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                  },
                ),
                for (final entry in AppSupportedLocales.entries)
                  ListTile(
                    leading: const Icon(Icons.language_rounded),
                    title: Text(entry.nativeName),
                    trailing: current == entry.code
                        ? Icon(
                            Icons.check_rounded,
                            color: Theme.of(sheetCtx).colorScheme.primary,
                          )
                        : null,
                    onTap: () async {
                      unawaited(HapticFeedback.selectionClick());
                      await prefs.setLocaleCode(entry.code);
                      if (sheetCtx.mounted) Navigator.of(sheetCtx).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleToggleAppLock(
    BuildContext context,
    AppLockController lock,
    bool enable,
  ) async {
    final l10n = context.l10n;
    if (enable) {
      final pin = await showPinSetupSheet(context);
      if (pin == null || !context.mounted) return;
      await lock.enableWithPin(pin);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.pinCreatedSnack)),
      );
      return;
    }

    final verified = await _verifyOwnerIdentity(
      context,
      lock,
      biometricReason: l10n.biometricVerifyDisableReason,
      pinTitle: l10n.verifyCurrentPinTitle,
      pinSubtitle: l10n.verifyToDisableLockSubtitle,
    );
    if (!verified || !context.mounted) return;
    await lock.disableLock();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.appLockDisabledSnack)),
    );
  }

  Future<void> _handleToggleBiometric(
    BuildContext context,
    AppLockController lock,
    bool enable,
  ) async {
    final l10n = context.l10n;
    if (!enable) {
      await lock.setBiometricEnabled(false);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.biometricDisabledSnack)),
      );
      return;
    }

    final ok = await lock.verifyBiometricsForAction(
      reason: l10n.biometricVerifyEnableReason,
      signInTitle: l10n.fingerprintUnlockTitle,
      cancelButton: l10n.cancelButton,
    );
    if (!context.mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.biometricFailedOrCancelledSnack)),
      );
      return;
    }

    await lock.setBiometricEnabled(true);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.biometricEnabledSnack)),
    );
  }

  Future<void> _handleChangePin(
    BuildContext context,
    AppLockController lock,
  ) async {
    final l10n = context.l10n;
    final verified = await _verifyOwnerIdentity(
      context,
      lock,
      biometricReason: l10n.biometricPromptReason,
      pinTitle: l10n.verifyCurrentPinTitle,
      pinSubtitle: l10n.changePinSubtitle,
    );
    if (!verified || !context.mounted) return;

    final newPin = await showPinSetupSheet(context);
    if (newPin == null || !context.mounted) return;
    await lock.updatePin(newPin);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.pinUpdatedSnack)),
    );
  }

  Future<bool> _verifyOwnerIdentity(
    BuildContext context,
    AppLockController lock, {
    required String biometricReason,
    required String pinTitle,
    required String pinSubtitle,
  }) async {
    final l10n = context.l10n;
    if (lock.isBiometricEnabled && lock.biometricAvailable) {
      final bioOk = await lock.verifyBiometricsForAction(
        reason: biometricReason,
        signInTitle: l10n.appTitle,
        cancelButton: l10n.cancelButton,
      );
      if (bioOk) return true;
      if (!context.mounted) return false;
    }
    return showPinVerifySheet(
      context,
      title: pinTitle,
      subtitle: pinSubtitle,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;

  const _SectionTitle(this.title);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        color: theme.colorScheme.primary,
        fontWeight: FontWeight.w600,
      ),
    );
  }
}
