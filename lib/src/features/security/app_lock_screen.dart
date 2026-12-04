import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/l10n/l10n_extensions.dart';
import 'app_lock_controller.dart';
import 'pin_dialogs.dart';

/// Multi-step modal sheet to create and confirm a 4–8 digit App PIN.
Future<String?> showPinSetupSheet(BuildContext context) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const _PinSetupSheet(),
  );
}

/// Modal sheet to verify the user's current PIN before sensitive Settings actions.
Future<bool> showPinVerifySheet(
  BuildContext context, {
  required String title,
  required String subtitle,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _PinVerifySheet(title: title, subtitle: subtitle),
  );
  return result == true;
}

/// Gate overlay rendered above Navigator when App Lock is active or transitioning.
class AppLockGate extends StatelessWidget {
  final Widget child;

  const AppLockGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final lock = context.watch<AppLockController>();
    final showOverlay = lock.isLocked || lock.isPrivacyShieldActive;

    return Stack(
      children: [
        child,
        if (showOverlay)
          Positioned.fill(
            child: PopScope(
              canPop: false,
              child: lock.isLocked
                  ? Overlay(
                      initialEntries: [
                        OverlayEntry(builder: (_) => const AppLockScreen()),
                      ],
                    )
                  : const _PrivacyCurtain(),
            ),
          ),
      ],
    );
  }
}

class _PrivacyCurtain extends StatelessWidget {
  const _PrivacyCurtain();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ColoredBox(
      color: theme.scaffoldBackgroundColor,
      child: Center(
        child: Icon(
          Icons.shield_rounded,
          size: 64,
          color: theme.colorScheme.primary.withValues(alpha: 0.7),
        ),
      ),
    );
  }
}

/// Full-screen lock screen with Fingerprint prompt and backup numeric PIN keypad.
class AppLockScreen extends StatefulWidget {
  const AppLockScreen({super.key});

  @override
  State<AppLockScreen> createState() => _AppLockScreenState();
}

class _AppLockScreenState extends State<AppLockScreen> {
  String _pin = '';
  String? _error;
  int _shakeTrigger = 0;
  bool _triggeredInitialBio = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybePromptBiometricOnOpen();
    });
  }

  Future<void> _maybePromptBiometricOnOpen() async {
    if (!mounted || _triggeredInitialBio) return;
    final lock = context.read<AppLockController>();
    if (!lock.isBiometricEnabled || !lock.biometricAvailable) return;
    _triggeredInitialBio = true;
    await _runBiometrics();
  }

  Future<void> _runBiometrics() async {
    final lock = context.read<AppLockController>();
    final l10n = context.l10n;
    await lock.unlockWithBiometrics(
      reason: l10n.biometricPromptReason,
      signInTitle: l10n.appLockScreenTitle,
      cancelButton: l10n.cancelButton,
    );
  }

  Future<void> _onDigit(String digit) async {
    final lock = context.read<AppLockController>();
    if (lock.isLockedOut || _pin.length >= 8) return;
    final next = '$_pin$digit';
    setState(() {
      _pin = next;
      _error = null;
    });

    final expectedLen = lock.storedPinLength;
    if (expectedLen != null && next.length == expectedLen) {
      await _submitPin();
    }
  }

  Future<void> _submitPin() async {
    final lock = context.read<AppLockController>();
    final l10n = context.l10n;
    if (lock.isLockedOut) return;
    if (_pin.length < 4) {
      setState(() {
        _error = l10n.pinDigitRequirementError;
        _shakeTrigger++;
      });
      return;
    }

    final unlocked = await lock.unlockWithPin(_pin);
    if (!mounted) return;
    if (!unlocked) {
      unawaited(HapticFeedback.heavyImpact());
      final lockout = lock.lockoutRemainingSeconds;
      final remaining =
          AppLockController.maxAttemptsBeforeCooldown - lock.failedAttempts;
      setState(() {
        _pin = '';
        _shakeTrigger++;
        _error = lockout > 0
            ? l10n.lockoutWaitMessage(lockout)
            : l10n.wrongPinAttemptsRemaining(remaining.clamp(1, 5));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final lock = context.watch<AppLockController>();
    final lockoutSec = lock.lockoutRemainingSeconds;
    final activeError =
        lockoutSec > 0 ? l10n.lockoutWaitMessage(lockoutSec) : _error;

    return ScaffoldMessenger(
      child: Scaffold(
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: theme.colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      lock.isBiometricEnabled && lock.biometricAvailable
                          ? Icons.fingerprint_rounded
                          : Icons.lock_rounded,
                      size: 32,
                      color: theme.colorScheme.onPrimaryContainer,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    l10n.appLockScreenTitle,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    l10n.appLockScreenSubtitle,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PinKeypadPanel(
                    pin: _pin,
                    errorText: activeError,
                    shakeTrigger: _shakeTrigger,
                    enabled: lockoutSec == 0,
                    showFingerprintButton:
                        lock.isBiometricEnabled && lock.biometricAvailable,
                    onFingerprintTap: _runBiometrics,
                    onDigitTap: _onDigit,
                    onBackspace: () {
                      if (_pin.isEmpty) return;
                      setState(() {
                        _pin = _pin.substring(0, _pin.length - 1);
                        _error = null;
                      });
                    },
                    onSubmit: _submitPin,
                  ),
                  if (lock.isBiometricEnabled && lock.biometricAvailable) ...[
                    const SizedBox(height: AppSpacing.sm),
                    FilledButton.tonalIcon(
                      onPressed: _runBiometrics,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: Text(l10n.useFingerprintButton),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PinSetupSheet extends StatefulWidget {
  const _PinSetupSheet();

  @override
  State<_PinSetupSheet> createState() => _PinSetupSheetState();
}

class _PinSetupSheetState extends State<_PinSetupSheet> {
  String _firstPin = '';
  String _currentPin = '';
  bool _confirmStep = false;
  String? _error;
  int _shake = 0;

  void _handleDigit(String digit) {
    if (_currentPin.length >= 8) return;
    setState(() {
      _currentPin = '$_currentPin$digit';
      _error = null;
    });
  }

  void _handleSubmit() {
    final l10n = context.l10n;
    if (_currentPin.length < 4) {
      setState(() {
        _error = l10n.pinDigitRequirementError;
        _shake++;
      });
      return;
    }

    if (!_confirmStep) {
      setState(() {
        _firstPin = _currentPin;
        _currentPin = '';
        _confirmStep = true;
        _error = null;
      });
      return;
    }

    if (_currentPin != _firstPin) {
      HapticFeedback.heavyImpact();
      setState(() {
        _currentPin = '';
        _error = l10n.pinsDoNotMatchError;
        _shake++;
      });
      return;
    }

    Navigator.of(context).pop(_currentPin);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 220),
              child: Column(
                key: ValueKey(_confirmStep),
                children: [
                  Text(
                    _confirmStep ? l10n.confirmPinTitle : l10n.setPinTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    _confirmStep
                        ? l10n.confirmPinSubtitle
                        : l10n.setPinSubtitle,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            PinKeypadPanel(
              pin: _currentPin,
              errorText: _error,
              shakeTrigger: _shake,
              onDigitTap: _handleDigit,
              onBackspace: () {
                if (_currentPin.isEmpty) return;
                setState(() {
                  _currentPin =
                      _currentPin.substring(0, _currentPin.length - 1);
                  _error = null;
                });
              },
              onSubmit: _handleSubmit,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(l10n.cancelButton),
            ),
          ],
        ),
      ),
    );
  }
}

class _PinVerifySheet extends StatefulWidget {
  final String title;
  final String subtitle;

  const _PinVerifySheet({required this.title, required this.subtitle});

  @override
  State<_PinVerifySheet> createState() => _PinVerifySheetState();
}

class _PinVerifySheetState extends State<_PinVerifySheet> {
  String _pin = '';
  String? _error;
  int _shake = 0;

  Future<void> _onDigit(String digit) async {
    final lock = context.read<AppLockController>();
    if (lock.isLockedOut || _pin.length >= 8) return;
    final next = '$_pin$digit';
    setState(() {
      _pin = next;
      _error = null;
    });
    if (lock.storedPinLength != null && next.length == lock.storedPinLength) {
      await _submit();
    }
  }

  Future<void> _submit() async {
    final lock = context.read<AppLockController>();
    final l10n = context.l10n;
    if (lock.isLockedOut) return;
    final valid = await lock.verifyCurrentPin(_pin);
    if (!mounted) return;
    if (valid) {
      Navigator.of(context).pop(true);
      return;
    }
    unawaited(HapticFeedback.heavyImpact());
    final lockout = lock.lockoutRemainingSeconds;
    setState(() {
      _pin = '';
      _shake++;
      _error = lockout > 0
          ? l10n.lockoutWaitMessage(lockout)
          : l10n.wrongPinError;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final lock = context.watch<AppLockController>();
    final lockoutSec = lock.lockoutRemainingSeconds;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xxs),
            Text(
              widget.subtitle,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.lg),
            PinKeypadPanel(
              pin: _pin,
              errorText:
                  lockoutSec > 0 ? l10n.lockoutWaitMessage(lockoutSec) : _error,
              shakeTrigger: _shake,
              enabled: lockoutSec == 0,
              onDigitTap: _onDigit,
              onBackspace: () {
                if (_pin.isEmpty) return;
                setState(() {
                  _pin = _pin.substring(0, _pin.length - 1);
                  _error = null;
                });
              },
              onSubmit: _submit,
            ),
            const SizedBox(height: AppSpacing.sm),
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancelButton),
            ),
          ],
        ),
      ),
    );
  }
}
