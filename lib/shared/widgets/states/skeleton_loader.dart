import 'package:flutter/material.dart';

import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';

/// A warm directional shimmer placeholder shown while content loads.
class SkeletonLoader extends StatefulWidget {
  const SkeletonLoader({
    this.width,
    this.height = 16,
    this.borderRadius,
    this.isCircle = false,
    super.key,
  });

  const SkeletonLoader.circle({required double size, super.key})
    : width = size,
      height = size,
      borderRadius = null,
      isCircle = true;

  final double? width;
  final double height;
  final BorderRadius? borderRadius;
  final bool isCircle;

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppDurations.shimmer,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (AppDurations.prefersReducedMotion(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseColor = isDark
        ? scheme.surfaceContainerLow
        : scheme.surfaceContainerHigh;
    final highlightColor = isDark
        ? scheme.surfaceContainerHighest
        : scheme.surfaceContainerLowest;
    final reduced = AppDurations.prefersReducedMotion(context);

    final shape = Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: baseColor,
        shape: widget.isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: widget.isCircle
            ? null
            : (widget.borderRadius ?? AppRadius.brMd),
      ),
    );

    if (reduced) return shape;

    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final slide = -1.0 + 3.0 * _controller.value;
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(slide - 1.0, -0.3),
            end: Alignment(slide + 0.2, 0.3),
            colors: [baseColor, highlightColor, baseColor],
            stops: const [0.1, 0.5, 0.9],
          ).createShader(bounds),
          child: child,
        );
      },
      child: shape,
    );
  }
}

/// Editorial layout-matching skeleton for the Home Dashboard loading state.
class DashboardSkeleton extends StatelessWidget {
  const DashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.md,
        104,
        AppSpacing.md,
        AppSpacing.xxl,
      ),
      children: const [
        SkeletonLoader(height: 190, borderRadius: AppRadius.brSection),
        SizedBox(height: AppSpacing.md),
        Row(
          children: [
            Expanded(
              child: SkeletonLoader(
                height: 108,
                borderRadius: AppRadius.brCard,
              ),
            ),
            SizedBox(width: AppSpacing.md),
            Expanded(
              child: SkeletonLoader(
                height: 108,
                borderRadius: AppRadius.brCard,
              ),
            ),
          ],
        ),
        SizedBox(height: AppSpacing.lg),
        SkeletonLoader(width: 140, height: 18),
        SizedBox(height: AppSpacing.sm),
        SkeletonLoader(height: 84, borderRadius: AppRadius.brCard),
        SizedBox(height: AppSpacing.sm),
        SkeletonLoader(height: 84, borderRadius: AppRadius.brCard),
      ],
    );
  }
}
