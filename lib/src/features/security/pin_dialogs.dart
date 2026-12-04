import 'package:flutter/material.dart';

import '../../core/constants/app_spacing.dart';
import '../../core/l10n/l10n_extensions.dart';
import '../../core/widgets/motion_widgets.dart';

/// Shared numeric PIN dot-display and tactile keypad used across Lock & Setup flows.
class PinKeypadPanel extends StatelessWidget {
  final String pin;
  final int maxLength;
  final int minLength;
  final String? errorText;
  final int shakeTrigger;
  final bool enabled;
  final bool showFingerprintButton;
  final VoidCallback? onFingerprintTap;
  final ValueChanged<String> onDigitTap;
  final VoidCallback onBackspace;
  final VoidCallback? onSubmit;

  const PinKeypadPanel({
    super.key,
    required this.pin,
    this.maxLength = 8,
    this.minLength = 4,
    this.errorText,
    this.shakeTrigger = 0,
    this.enabled = true,
    this.showFingerprintButton = false,
    this.onFingerprintTap,
    required this.onDigitTap,
    required this.onBackspace,
    this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    final canSubmit = enabled && pin.length >= minLength && onSubmit != null;
    final dotCount = pin.length < 4 ? 4 : pin.length;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AppLockShake(
          shakeTrigger: shakeTrigger,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(dotCount, (i) {
              final filled = i < pin.length;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 140),
                curve: Curves.easeOutCubic,
                margin: const EdgeInsets.symmetric(horizontal: 6),
                width: filled ? 16 : 14,
                height: filled ? 16 : 14,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: filled
                      ? theme.colorScheme.primary
                      : Colors.transparent,
                  border: Border.all(
                    width: 2,
                    color: errorText != null
                        ? theme.colorScheme.error
                        : (filled
                            ? theme.colorScheme.primary
                            : theme.colorScheme.outline),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 180),
          child: errorText != null
              ? Padding(
                  key: ValueKey(errorText),
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  child: Text(
                    errorText!,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                )
              : const SizedBox(height: 18),
        ),
        const SizedBox(height: AppSpacing.md),
        // Enforce LTR keypad order so digits 1-2-3 follow familiar hardware phone layout.
        Directionality(
          textDirection: TextDirection.ltr,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 280),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildRow(context, const ['1', '2', '3']),
                const SizedBox(height: AppSpacing.sm),
                _buildRow(context, const ['4', '5', '6']),
                const SizedBox(height: AppSpacing.sm),
                _buildRow(context, const ['7', '8', '9']),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    if (showFingerprintButton && onFingerprintTap != null)
                      _KeypadActionButton(
                        icon: Icons.fingerprint_rounded,
                        tooltip: l10n.useFingerprintButton,
                        onTap: enabled ? onFingerprintTap : null,
                      )
                    else
                      _KeypadActionButton(
                        icon: Icons.backspace_outlined,
                        tooltip: l10n.numpadBackspaceTooltip,
                        onTap: enabled && pin.isNotEmpty ? onBackspace : null,
                      ),
                    _KeypadDigitButton(
                      digit: '0',
                      onTap: enabled && pin.length < maxLength
                          ? () => onDigitTap('0')
                          : null,
                    ),
                    if (canSubmit)
                      _KeypadActionButton(
                        icon: Icons.check_rounded,
                        tooltip: l10n.confirmPinTitle,
                        filled: true,
                        onTap: onSubmit,
                      )
                    else if (showFingerprintButton)
                      _KeypadActionButton(
                        icon: Icons.backspace_outlined,
                        tooltip: l10n.numpadBackspaceTooltip,
                        onTap: enabled && pin.isNotEmpty ? onBackspace : null,
                      )
                    else
                      const SizedBox(width: 56, height: 56),
                  ],
                ),
                if (showFingerprintButton && canSubmit) ...[
                  const SizedBox(height: AppSpacing.xs),
                  TextButton.icon(
                    onPressed: enabled && pin.isNotEmpty ? onBackspace : null,
                    icon: const Icon(Icons.backspace_outlined, size: 18),
                    label: Text(l10n.numpadBackspaceTooltip),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRow(BuildContext context, List<String> digits) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        for (final d in digits)
          _KeypadDigitButton(
            digit: d,
            onTap: enabled && pin.length < maxLength
                ? () => onDigitTap(d)
                : null,
          ),
      ],
    );
  }
}

class _KeypadDigitButton extends StatelessWidget {
  final String digit;
  final VoidCallback? onTap;

  const _KeypadDigitButton({required this.digit, this.onTap});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppTapScale(
      borderRadius: BorderRadius.circular(28),
      onTap: onTap,
      child: Container(
        width: 56,
        height: 56,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: theme.colorScheme.surfaceContainerHigh,
        ),
        child: Text(
          digit,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _KeypadActionButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final bool filled;
  final VoidCallback? onTap;

  const _KeypadActionButton({
    required this.icon,
    required this.tooltip,
    this.filled = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: tooltip,
      button: true,
      child: Tooltip(
        message: tooltip,
        child: AppTapScale(
          borderRadius: BorderRadius.circular(28),
          onTap: onTap,
          child: Container(
            width: 56,
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: filled
                  ? theme.colorScheme.primary
                  : Colors.transparent,
            ),
            child: Icon(
              icon,
              size: 26,
              color: onTap == null
                  ? theme.disabledColor
                  : (filled
                      ? theme.colorScheme.onPrimary
                      : theme.colorScheme.primary),
            ),
          ),
        ),
      ),
    );
  }
}
