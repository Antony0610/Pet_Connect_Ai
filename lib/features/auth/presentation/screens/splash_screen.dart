import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';

/// Editorial launch screen for **PetConnect AI — Clinical Herbarium**.
///
/// Replaces drifting paw clip-art and lavender gradients with a calm
/// Warm Bone / Obsidian Pine canvas, a custom-drawn concentric collar-signal
/// emblem, Fraunces display wordmark settle, and snappy 1.35s minimum display.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  static const _minDisplay = Duration(milliseconds: 1350);

  late final AnimationController _entrance;
  late final AnimationController _pulse;
  late final Future<void> _minDelay;
  bool _navigated = false;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..forward();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    )..repeat();
    _minDelay = Future<void>.delayed(_minDisplay);
  }

  @override
  void dispose() {
    _entrance.dispose();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _goWhenReady(String destination) async {
    if (_navigated) return;
    await _minDelay;
    if (!mounted || _navigated) return;
    _navigated = true;
    context.go(destination);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final reduced = AppDurations.prefersReducedMotion(context);
    if (reduced && _entrance.value < 1.0) {
      _entrance.value = 1.0;
    }

    ref.listen(splashDestinationProvider, (previous, next) {
      next.whenData(_goWhenReady);
    });

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle radial ambient warmth behind emblem (no neon SaaS glow)
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, -0.15),
                radius: 0.9,
                colors: [
                  scheme.primaryContainer.withValues(alpha: 0.55),
                  scheme.surface,
                ],
              ),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
              child: Column(
                children: [
                  const Spacer(flex: 3),
                  // Custom geometric collar-signal ring draw
                  AnimatedBuilder(
                    animation: Listenable.merge([_entrance, _pulse]),
                    builder: (context, _) {
                      final draw = AppDurations.standard.transform(
                        _entrance.value.clamp(0.0, 0.75) / 0.75,
                      );
                      return SizedBox(
                        width: 112,
                        height: 112,
                        child: CustomPaint(
                          painter: _CollarEmblemPainter(
                            progress: draw,
                            pulsePhase: reduced ? 0.0 : _pulse.value,
                            primary: scheme.primary,
                            brass: scheme.tertiary,
                            hairline: scheme.outlineVariant,
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  // Fraunces editorial wordmark with letter-space settle
                  AnimatedBuilder(
                    animation: _entrance,
                    builder: (context, _) {
                      final t = AppDurations.emphasizedDecelerate.transform(
                        ((_entrance.value - 0.18) / 0.65).clamp(0.0, 1.0),
                      );
                      return Opacity(
                        opacity: t,
                        child: Transform.translate(
                          offset: Offset(0, 14 * (1 - t)),
                          child: Text(
                            'PetConnect',
                            style: Theme.of(context).textTheme.displaySmall
                                ?.copyWith(
                                  color: scheme.onSurface,
                                  letterSpacing: -0.9 + (1 - t) * 1.4,
                                ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  AnimatedBuilder(
                    animation: _entrance,
                    builder: (context, _) {
                      final t = AppDurations.standard.transform(
                        ((_entrance.value - 0.36) / 0.55).clamp(0.0, 1.0),
                      );
                      return Opacity(
                        opacity: t,
                        child: Text(
                          'CLINICAL HEALTH & RECOVERY',
                          style: AppTypography.mono(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.8,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    },
                  ),
                  const Spacer(flex: 3),
                  // Minimal hairline progress rule at bottom
                  AnimatedBuilder(
                    animation: _pulse,
                    builder: (context, _) {
                      return Container(
                        width: 96,
                        height: 2,
                        clipBehavior: Clip.antiAlias,
                        decoration: BoxDecoration(
                          color: scheme.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        alignment: Alignment(
                          reduced ? 0 : (-1.0 + 2.0 * _pulse.value),
                          0,
                        ),
                        child: FractionallySizedBox(
                          widthFactor: 0.42,
                          child: Container(
                            decoration: BoxDecoration(
                              color: scheme.primary,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppSpacing.xl),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Custom line-art emblem representing a smart collar signal + vital pulse.
class _CollarEmblemPainter extends CustomPainter {
  _CollarEmblemPainter({
    required this.progress,
    required this.pulsePhase,
    required this.primary,
    required this.brass,
    required this.hairline,
  });

  final double progress;
  final double pulsePhase;
  final Color primary;
  final Color brass;
  final Color hairline;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width * 0.44;
    final innerRadius = size.width * 0.30;

    // Outer subtle breathing pulse ring
    final pulsePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = primary.withValues(alpha: (1.0 - pulsePhase) * 0.35 * progress);
    canvas.drawCircle(center, outerRadius + pulsePhase * 12, pulsePaint);

    // Base hairline guide circle
    final guidePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = hairline;
    canvas.drawCircle(center, outerRadius, guidePaint);

    // Animated botanical pine arc sweep
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = primary;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerRadius),
      -math.pi / 2,
      math.pi * 2 * progress,
      false,
      arcPaint,
    );

    // Inner precision ring
    final innerPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = primary.withValues(alpha: 0.35 * progress);
    canvas.drawCircle(center, innerRadius, innerPaint);

    // Crisp pulse trace across center
    if (progress > 0.25) {
      final traceT = ((progress - 0.25) / 0.75).clamp(0.0, 1.0);
      final fullPath = Path()
        ..moveTo(center.dx - 24, center.dy)
        ..lineTo(center.dx - 11, center.dy)
        ..lineTo(center.dx - 5, center.dy - 14)
        ..lineTo(center.dx + 3, center.dy + 13)
        ..lineTo(center.dx + 9, center.dy - 5)
        ..lineTo(center.dx + 14, center.dy)
        ..lineTo(center.dx + 24, center.dy);
      final metric = fullPath.computeMetrics().first;
      final drawn = metric.extractPath(0, metric.length * traceT);
      final tracePaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = primary;
      canvas.drawPath(drawn, tracePaint);
    }

    // Small burnished brass verification beacon at 12 o'clock
    if (progress > 0.8) {
      final dotT = ((progress - 0.8) / 0.2).clamp(0.0, 1.0);
      final dotPaint = Paint()..color = brass.withValues(alpha: dotT);
      canvas.drawCircle(
        Offset(center.dx, center.dy - outerRadius),
        4.0 * dotT,
        dotPaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _CollarEmblemPainter old) =>
      old.progress != progress ||
      old.pulsePhase != pulsePhase ||
      old.primary != primary;
}
