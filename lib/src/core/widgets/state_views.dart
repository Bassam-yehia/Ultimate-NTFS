import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../constants/app_spacing.dart';
import '../l10n/l10n_extensions.dart';

/// Empty state widget following the 4-state UI standard.
class EmptyStateView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onAction;
  final String? actionLabel;

  const EmptyStateView({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.onAction,
    this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.outline),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonal(
                onPressed: onAction,
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Error state widget with explicit retry action.
class ErrorStateView extends StatelessWidget {
  final String? title;
  final String message;
  final VoidCallback? onRetry;

  const ErrorStateView({
    super.key,
    this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = context.l10n;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline_rounded,
              size: 56,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: AppSpacing.md),
            Text(
              title ?? l10n.couldNotLoadStorageTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              message,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: AppSpacing.lg),
              FilledButton.tonalIcon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded),
                label: Text(l10n.retryButton),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shimmer loading skeleton matching file list rows (icon + title + metadata bars).
class LoadingListPlaceholder extends StatelessWidget {
  final int itemCount;

  const LoadingListPlaceholder({super.key, this.itemCount = 6});

  @override
  Widget build(BuildContext context) {
    return _ShimmerWrapper(
      child: ListView.separated(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, index) => _ShimmerFileRow(isOdd: index.isOdd),
      ),
    );
  }
}

/// Shimmer loading skeleton matching folder grid cards.
class LoadingGridPlaceholder extends StatelessWidget {
  final int crossAxisCount;
  final int itemCount;

  const LoadingGridPlaceholder({
    super.key,
    this.crossAxisCount = 3,
    this.itemCount = 9,
  });

  @override
  Widget build(BuildContext context) {
    final baseColor = Theme.of(context).colorScheme.surfaceContainerHighest;
    return _ShimmerWrapper(
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.md),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: crossAxisCount,
          mainAxisSpacing: AppSpacing.sm,
          crossAxisSpacing: AppSpacing.sm,
          childAspectRatio: 0.88,
        ),
        itemCount: itemCount,
        itemBuilder: (_, _) => Container(
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            color: baseColor.withValues(alpha: 0.55),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _SkeletonBox(width: 48, height: 48, radius: 14),
              SizedBox(height: AppSpacing.sm),
              _SkeletonBox(width: 72, height: 12, radius: 6),
              SizedBox(height: 6),
              _SkeletonBox(width: 46, height: 10, radius: 5),
            ],
          ),
        ),
      ),
    );
  }
}

/// Shimmer placeholder card used on Home screen while scanning storage volumes.
class StorageVolumeShimmerCard extends StatelessWidget {
  const StorageVolumeShimmerCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const Card(
      child: _ShimmerWrapper(
        child: Padding(
          padding: EdgeInsets.all(AppSpacing.md),
          child: Column(
            children: [
              _ShimmerVolumeRow(),
              SizedBox(height: AppSpacing.md),
              Divider(height: 1),
              SizedBox(height: AppSpacing.md),
              _ShimmerVolumeRow(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShimmerWrapper extends StatelessWidget {
  final Widget child;

  const _ShimmerWrapper({required this.child});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final baseColor = isDark
        ? theme.colorScheme.surfaceContainerHighest
        : theme.colorScheme.surfaceContainerHighest;
    final highlightColor = isDark
        ? theme.colorScheme.surfaceContainerHigh
        : theme.colorScheme.surface;

    return Shimmer.fromColors(
      baseColor: baseColor.withValues(alpha: 0.72),
      highlightColor: highlightColor.withValues(alpha: 0.95),
      enabled: !MediaQuery.disableAnimationsOf(context),
      direction: context.isRtl ? ShimmerDirection.rtl : ShimmerDirection.ltr,
      period: const Duration(milliseconds: 1350),
      child: child,
    );
  }
}

class _ShimmerFileRow extends StatelessWidget {
  final bool isOdd;

  const _ShimmerFileRow({required this.isOdd});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Row(
        children: [
          const _SkeletonBox(width: 44, height: 44, radius: 14),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FractionallySizedBox(
                  widthFactor: isOdd ? 0.56 : 0.72,
                  child: const _SkeletonBox(height: 14, radius: 7),
                ),
                const SizedBox(height: 8),
                FractionallySizedBox(
                  widthFactor: isOdd ? 0.36 : 0.44,
                  child: const _SkeletonBox(height: 10, radius: 5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ShimmerVolumeRow extends StatelessWidget {
  const _ShimmerVolumeRow();

  @override
  Widget build(BuildContext context) {
    return const Row(
      children: [
        _SkeletonBox(width: 44, height: 44, radius: 14),
        SizedBox(width: AppSpacing.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SkeletonBox(width: 150, height: 14, radius: 7),
              SizedBox(height: 8),
              _SkeletonBox(width: 210, height: 10, radius: 5),
              SizedBox(height: 8),
              _SkeletonBox(height: 5, radius: 4),
            ],
          ),
        ),
      ],
    );
  }
}

class _SkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const _SkeletonBox({
    this.width,
    required this.height,
    required this.radius,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width ?? double.infinity,
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}
