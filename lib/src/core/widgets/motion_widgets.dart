import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_staggered_animations/flutter_staggered_animations.dart';

/// Tactile press scale animation for cards, tiles, and prominent buttons.
/// Respects system reduced-motion preferences via [MediaQuery.disableAnimationsOf].
class AppTapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final BorderRadius? borderRadius;
  final double pressedScale;
  final bool enableHaptic;

  const AppTapScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.borderRadius,
    this.pressedScale = 0.965,
    this.enableHaptic = true,
  });

  @override
  State<AppTapScale> createState() => _AppTapScaleState();
}

class _AppTapScaleState extends State<AppTapScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    if (mounted) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final enabled = widget.onTap != null || widget.onLongPress != null;

    Widget content = widget.child;
    if (enabled && widget.onTap != null) {
      content = Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: widget.borderRadius ?? BorderRadius.circular(16),
          onTapDown: (_) => _setPressed(true),
          onTapCancel: () => _setPressed(false),
          onTapUp: (_) => _setPressed(false),
          onTap: () {
            if (widget.enableHaptic) {
              HapticFeedback.selectionClick();
            }
            widget.onTap?.call();
          },
          onLongPress: widget.onLongPress,
          child: content,
        ),
      );
    }

    if (reduceMotion) return content;

    return AnimatedScale(
      scale: _pressed ? widget.pressedScale : 1.0,
      duration: const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: content,
    );
  }
}

/// Staggered list/grid item entrance wrapping [flutter_staggered_animations].
/// Indices are clamped to [maxStaggerIndex] so large folders remain responsive at 60/120 FPS.
class AppStaggeredItem extends StatelessWidget {
  final int index;
  final int? columnCount;
  final Widget child;
  final int maxStaggerIndex;
  final Duration duration;

  const AppStaggeredItem.list({
    super.key,
    required this.index,
    required this.child,
    this.maxStaggerIndex = 10,
    this.duration = const Duration(milliseconds: 240),
  }) : columnCount = null;

  const AppStaggeredItem.grid({
    super.key,
    required this.index,
    required int this.columnCount,
    required this.child,
    this.maxStaggerIndex = 12,
    this.duration = const Duration(milliseconds: 240),
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return child;
    }

    final clampedPos = index.clamp(0, maxStaggerIndex);
    final animatedChild = SlideAnimation(
      verticalOffset: 20.0,
      child: FadeInAnimation(child: child),
    );

    if (columnCount != null) {
      return AnimationConfiguration.staggeredGrid(
        position: clampedPos,
        columnCount: columnCount!,
        duration: duration,
        delay: const Duration(milliseconds: 28),
        child: animatedChild,
      );
    }

    return AnimationConfiguration.staggeredList(
      position: clampedPos,
      duration: duration,
      delay: const Duration(milliseconds: 24),
      child: animatedChild,
    );
  }
}

/// Smooth collapse + shrink transition applied to items currently being deleted.
class AppAnimatedDeleteWrapper extends StatelessWidget {
  final bool isDeleting;
  final Widget child;

  const AppAnimatedDeleteWrapper({
    super.key,
    required this.isDeleting,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return isDeleting ? const SizedBox.shrink() : child;
    }

    return AnimatedSize(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOutCubic,
      alignment: AlignmentDirectional.topCenter,
      child: isDeleting
          ? const SizedBox(width: double.infinity, height: 0)
          : AnimatedOpacity(
              opacity: isDeleting ? 0.0 : 1.0,
              duration: const Duration(milliseconds: 180),
              child: child,
            ),
    );
  }
}

/// Subtle horizontal shake feedback for invalid PIN entry.
class AppLockShake extends StatefulWidget {
  final int shakeTrigger;
  final Widget child;

  const AppLockShake({
    super.key,
    required this.shakeTrigger,
    required this.child,
  });

  @override
  State<AppLockShake> createState() => _AppLockShakeState();
}

class _AppLockShakeState extends State<AppLockShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 340),
    );
  }

  @override
  void didUpdateWidget(covariant AppLockShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shakeTrigger != oldWidget.shakeTrigger &&
        widget.shakeTrigger > 0 &&
        !MediaQuery.disableAnimationsOf(context)) {
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final t = _controller.value;
        final decay = 1.0 - t;
        final dx = (t == 0 || t == 1)
            ? 0.0
            : (10.0 * decay * _sineWave(t * 3.0));
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
    );
  }

  double _sineWave(double cycles) {
    final frac = cycles - cycles.floor();
    // Lightweight smooth triangle-sine approximation without math import bloat.
    if (frac < 0.25) return frac * 4.0;
    if (frac < 0.75) return 2.0 - (frac * 4.0);
    return (frac * 4.0) - 4.0;
  }
}
