import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';

/// Staggered editorial reveal (`translateY` + `opacity`).
/// Automatically renders instantaneously when the OS requests reduced motion.
class MotionReveal extends StatefulWidget {
  const MotionReveal({
    required this.child,
    this.index = 0,
    this.delay,
    this.duration = AppDurations.long1,
    this.offsetY = 16.0,
    super.key,
  });

  final Widget child;
  final int index;
  final Duration? delay;
  final Duration duration;
  final double offsetY;

  @override
  State<MotionReveal> createState() => _MotionRevealState();
}

class _MotionRevealState extends State<MotionReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _slide;
  Timer? _delayTimer;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _opacity = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.85, curve: AppDurations.standard),
    );
    _slide = CurvedAnimation(
      parent: _controller,
      curve: AppDurations.emphasizedDecelerate,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    if (AppDurations.prefersReducedMotion(context)) {
      _controller.value = 1.0;
      return;
    }

    final wait = widget.delay ?? AppDurations.staggerDelay(widget.index);
    if (wait == Duration.zero) {
      unawaited(_controller.forward());
    } else {
      _delayTimer = Timer(wait, () {
        if (mounted) unawaited(_controller.forward());
      });
    }
  }

  @override
  void dispose() {
    _delayTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) => Opacity(
        opacity: _opacity.value,
        child: Transform.translate(
          offset: Offset(0, widget.offsetY * (1.0 - _slide.value)),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// Crisp hairline dossier card with tactile press compression and haptic snap.
/// Replaces heavy blur surfaces inside scrolling lists for 60/120fps fluidity.
class TactileCard extends StatefulWidget {
  const TactileCard({
    required this.child,
    this.onTap,
    this.padding = AppSpacing.cardPadding,
    this.borderRadius = AppRadius.brCard,
    this.backgroundColor,
    this.borderColor,
    this.accentRuleColor,
    super.key,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;
  final BorderRadius borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;

  /// Optional 3px editorial left rule accent (e.g. Botanical Pine / Terracotta).
  final Color? accentRuleColor;

  @override
  State<TactileCard> createState() => _TactileCardState();
}

class _TactileCardState extends State<TactileCard> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = AppDurations.prefersReducedMotion(context);
    final borderCol = _pressed && widget.onTap != null
        ? scheme.primary.withValues(alpha: 0.45)
        : (widget.borderColor ?? scheme.outlineVariant);

    Widget inner = Padding(padding: widget.padding, child: widget.child);
    if (widget.accentRuleColor != null) {
      inner = DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: widget.accentRuleColor!, width: 3),
          ),
        ),
        child: inner,
      );
    }

    final decorated = AnimatedContainer(
      duration: reduced ? Duration.zero : AppDurations.short3,
      curve: AppDurations.standard,
      decoration: BoxDecoration(
        color: widget.backgroundColor ?? scheme.surfaceContainerLowest,
        borderRadius: widget.borderRadius,
        border: Border.all(color: borderCol, width: 1),
      ),
      clipBehavior: Clip.antiAlias,
      child: inner,
    );

    if (widget.onTap == null) return decorated;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _setPressed(true),
      onTapUp: (_) => _setPressed(false),
      onTapCancel: () => _setPressed(false),
      onTap: () {
        HapticFeedback.selectionClick();
        widget.onTap!();
      },
      child: AnimatedScale(
        scale: (_pressed && !reduced) ? 0.978 : 1.0,
        duration: reduced ? Duration.zero : AppDurations.short3,
        curve: AppDurations.standard,
        child: decorated,
      ),
    );
  }
}

/// Smoothly rolls numeric telemetry values using tabular JetBrains Mono figures.
class RollingCounter extends StatelessWidget {
  const RollingCounter({
    required this.value,
    this.duration = AppDurations.long2,
    this.suffix = '',
    this.prefix = '',
    this.style,
    super.key,
  });

  final num value;
  final Duration duration;
  final String suffix;
  final String prefix;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle =
        style ??
        AppTypography.mono(
          fontSize: 22,
          fontWeight: FontWeight.w700,
          color: Theme.of(context).colorScheme.onSurface,
        );

    if (AppDurations.prefersReducedMotion(context)) {
      return Text('$prefix${value.round()}$suffix', style: effectiveStyle);
    }

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: AppDurations.standard,
      builder: (context, animatedValue, _) {
        final formatted = value is int
            ? animatedValue.round().toString()
            : animatedValue.toStringAsFixed(1);
        return Text('$prefix$formatted$suffix', style: effectiveStyle);
      },
    );
  }
}

/// Calm radial beacon indicating live collar, SOS, or realtime inquiry activity.
class LivePulseDot extends StatefulWidget {
  const LivePulseDot({
    this.color,
    this.size = 8,
    super.key,
  });

  final Color? color;
  final double size;

  @override
  State<LivePulseDot> createState() => _LivePulseDotState();
}

class _LivePulseDotState extends State<LivePulseDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    final reduced = AppDurations.prefersReducedMotion(context);

    if (reduced) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
    }

    return SizedBox(
      width: widget.size * 2.4,
      height: widget.size * 2.4,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeOut.transform(_controller.value);
          return Stack(
            alignment: Alignment.center,
            children: [
              Transform.scale(
                scale: 0.7 + 1.4 * t,
                child: Container(
                  width: widget.size,
                  height: widget.size,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color.withValues(alpha: (1 - t) * 0.45),
                  ),
                ),
              ),
              Container(
                width: widget.size,
                height: widget.size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Animated smooth ECG-inspired telemetry wave for smart-collar dashboards.
class TelemetryWave extends StatefulWidget {
  const TelemetryWave({
    this.color,
    this.height = 48,
    this.strokeWidth = 2.0,
    super.key,
  });

  final Color? color;
  final double height;
  final double strokeWidth;

  @override
  State<TelemetryWave> createState() => _TelemetryWaveState();
}

class _TelemetryWaveState extends State<TelemetryWave>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2800),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? Theme.of(context).colorScheme.primary;
    final reduced = AppDurations.prefersReducedMotion(context);

    return SizedBox(
      height: widget.height,
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _TelemetryWavePainter(
            phase: reduced ? 0.0 : _controller.value * math.pi * 2,
            color: color,
            strokeWidth: widget.strokeWidth,
          ),
        ),
      ),
    );
  }
}

class _TelemetryWavePainter extends CustomPainter {
  _TelemetryWavePainter({
    required this.phase,
    required this.color,
    required this.strokeWidth,
  });

  final double phase;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final baseline = size.height * 0.56;
    final path = Path();
    const samples = 80;
    for (var i = 0; i <= samples; i++) {
      final x = (i / samples) * size.width;
      final t = (i / samples) * math.pi * 4 + phase;
      final envelope = math.sin((i / samples) * math.pi);
      // Organic damped pulse spike
      final beat = math.pow(math.max(0.0, math.sin(t * 0.7)), 14).toDouble();
      final y = baseline - (beat * size.height * 0.42 + math.sin(t) * 2.5) * envelope;
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..color = color;

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TelemetryWavePainter old) =>
      old.phase != phase || old.color != color;
}
