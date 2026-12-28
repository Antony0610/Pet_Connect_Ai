import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/session_service.dart';
import 'package:petconnect_ai/router/route_paths.dart';

/// Editorial launch screen for **PetConnect AI — Clinical Herbarium**.
///
/// Displays the real PetConnect launcher emblem framed inside a calm
/// concentric collar-ring reveal with a burnished brass verification arc
/// and 4-point AI sparkle glint.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  static const _minDisplay = Duration(milliseconds: 1350);

  late final AnimationController _entrance;
  late final AnimationController _ambient;
  late final Future<void> _minDelay;
  Timer? _timeoutTimer;
  bool _navigated = false;
  bool _timedOut = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _entrance = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1050),
    )..forward();
    _ambient = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    )..repeat();

    final hasActiveSession =
        ref.read(supabaseClientProvider).auth.currentSession != null;
    _minDelay = hasActiveSession
        ? Future<void>.value()
        : Future<void>.delayed(_minDisplay);

    _startTimeout();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final current = ref.read(splashDestinationProvider);
      current.when(
        data: _goWhenReady,
        error: (e, _) => _showError(e),
        loading: () {},
      );
    });
  }

  void _startTimeout() {
    _timeoutTimer?.cancel();
    _timeoutTimer = Timer(const Duration(seconds: 8), () {
      if (!mounted || _navigated) return;
      setState(() {
        _timedOut = true;
        _errorMessage =
            'Taking longer than expected to load your account. Check your connection and try again.';
      });
    });
  }

  void _showError(Object error) {
    _timeoutTimer?.cancel();
    if (!mounted || _navigated) return;
    setState(() {
      _timedOut = false;
      _errorMessage = error.toString().replaceFirst('Exception: ', '');
    });
  }

  void _retry() {
    setState(() {
      _errorMessage = null;
      _timedOut = false;
    });
    _startTimeout();
    ref.invalidate(currentUserProfileProvider);
    ref.invalidate(splashDestinationProvider);
  }

  Future<void> _backToSignIn() async {
    _timeoutTimer?.cancel();
    await ref.read(sessionServiceProvider).signOutAndReset();
    if (mounted) {
      _navigated = true;
      context.go(RoutePaths.login);
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _entrance.dispose();
    _ambient.dispose();
    super.dispose();
  }

  Future<void> _goWhenReady(String destination) async {
    if (_navigated) return;
    _timeoutTimer?.cancel();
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
      next.when(
        data: _goWhenReady,
        error: (e, _) => _showError(e),
        loading: () {},
      );
    });

    return Scaffold(
      backgroundColor: scheme.surface,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Subtle radial ambient warmth behind brand mark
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
                  // Real PetConnect app logo inside concentric collar-ring reveal
                  AnimatedBuilder(
                    animation: Listenable.merge([_entrance, _ambient]),
                    builder: (context, child) {
                      final draw = AppDurations.standard.transform(
                        _entrance.value.clamp(0.0, 0.78) / 0.78,
                      );
                      final scale = reduced
                          ? 1.0
                          : 0.86 +
                                0.14 *
                                    AppDurations.emphasizedDecelerate.transform(
                                      _entrance.value.clamp(0.0, 0.85) / 0.85,
                                    );
                      return SizedBox(
                        width: 148,
                        height: 148,
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            CustomPaint(
                              size: const Size.square(148),
                              painter: _BrandRingPainter(
                                progress: draw,
                                ambientPhase: reduced ? 0.0 : _ambient.value,
                                primary: scheme.primary,
                                brass: scheme.tertiary,
                                hairline: scheme.outlineVariant,
                              ),
                            ),
                            Opacity(
                              opacity: draw,
                              child: Transform.scale(
                                scale: scale,
                                child: child,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    child: Container(
                      width: 96,
                      height: 96,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(26),
                        boxShadow: [
                          BoxShadow(
                            color: scheme.primary.withValues(alpha: 0.22),
                            blurRadius: 24,
                            offset: const Offset(0, 10),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(26),
                        child: Image.asset(
                          'assets/icons/app_icon.png',
                          fit: BoxFit.cover,
                          cacheWidth: 288,
                          cacheHeight: 288,
                          errorBuilder: (_, __, ___) => ColoredBox(
                            color: scheme.primary,
                            child: Icon(
                              Icons.pets_rounded,
                              size: 46,
                              color: scheme.onPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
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
                          'CARE • PASSPORT • RECOVERY',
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
                  if (_errorMessage != null) ...[
                    Icon(
                      _timedOut
                          ? Icons.wifi_off_rounded
                          : Icons.error_outline_rounded,
                      size: 28,
                      color: scheme.error,
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      _errorMessage!,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Wrap(
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _retry,
                          icon: const Icon(Icons.refresh_rounded, size: 18),
                          label: const Text('Retry'),
                        ),
                        OutlinedButton(
                          onPressed: _backToSignIn,
                          child: const Text('Back to Sign In'),
                        ),
                      ],
                    ),
                  ] else
                    // Minimal hairline progress rule at bottom
                    AnimatedBuilder(
                      animation: _ambient,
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
                            reduced ? 0 : (-1.0 + 2.0 * _ambient.value),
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

/// Concentric botanical collar ring with orbiting AI sparkle glint.
class _BrandRingPainter extends CustomPainter {
  _BrandRingPainter({
    required this.progress,
    required this.ambientPhase,
    required this.primary,
    required this.brass,
    required this.hairline,
  });

  final double progress;
  final double ambientPhase;
  final Color primary;
  final Color brass;
  final Color hairline;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final outerRadius = size.width * 0.46;

    // Gentle expanding halo ring (radar/collar signal feel, no ECG)
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = primary.withValues(
        alpha: (1.0 - ambientPhase) * 0.28 * progress,
      );
    canvas.drawCircle(center, outerRadius + ambientPhase * 10, ringPaint);

    // Base hairline guide circle
    final guidePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = hairline.withValues(alpha: 0.7);
    canvas.drawCircle(center, outerRadius, guidePaint);

    // Animated botanical pine collar arc sweep
    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..color = primary;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: outerRadius),
      -math.pi / 2 + ambientPhase * math.pi * 0.25,
      math.pi * 1.65 * progress,
      false,
      arcPaint,
    );

    // Small 4-point AI sparkle star orbiting the collar ring
    if (progress > 0.65) {
      final starT = ((progress - 0.65) / 0.35).clamp(0.0, 1.0);
      final angle = -math.pi / 4 + ambientPhase * math.pi * 2;
      final starCenter = Offset(
        center.dx + math.cos(angle) * outerRadius,
        center.dy + math.sin(angle) * outerRadius,
      );
      final twinkle = 0.78 + 0.22 * math.sin(ambientPhase * math.pi * 4);
      _drawFourPointStar(
        canvas,
        starCenter,
        6.5 * starT * twinkle,
        brass.withValues(alpha: starT),
      );
    }
  }

  void _drawFourPointStar(Canvas canvas, Offset c, double r, Color color) {
    final inner = r * 0.28;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..lineTo(c.dx + inner, c.dy - inner)
      ..lineTo(c.dx + r, c.dy)
      ..lineTo(c.dx + inner, c.dy + inner)
      ..lineTo(c.dx, c.dy + r)
      ..lineTo(c.dx - inner, c.dy + inner)
      ..lineTo(c.dx - r, c.dy)
      ..lineTo(c.dx - inner, c.dy - inner)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _BrandRingPainter old) =>
      old.progress != progress ||
      old.ambientPhase != ambientPhase ||
      old.primary != primary ||
      old.brass != brass;
}
