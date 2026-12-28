import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/mascot_provider.dart';

/// Available 3D AI Mascot Companion styles.
enum AiMascotStyle {
  classic, // Aero (3D Companion Bot)
  cat, // Neko (3D Cat Bot)
  dog, // Pup (3D Dog Bot)
  astral, // Astral (3D Space Chibi)
}

extension AiMascotStyleExt on AiMascotStyle {
  /// Kept for compatibility; live widgets render the sculpted 3D character.
  String get assetPath => switch (this) {
    AiMascotStyle.classic => 'assets/images/ai_mascot_classic.jpg',
    AiMascotStyle.cat => 'assets/images/ai_mascot_cat.jpg',
    AiMascotStyle.dog => 'assets/images/ai_mascot_dog.jpg',
    AiMascotStyle.astral => 'assets/images/ai_mascot_astral.jpg',
  };

  String get shortName => switch (this) {
    AiMascotStyle.classic => 'Aero',
    AiMascotStyle.cat => 'Neko',
    AiMascotStyle.dog => 'Pup',
    AiMascotStyle.astral => 'Astral',
  };

  String get displayName => switch (this) {
    AiMascotStyle.classic => 'Aero Bot',
    AiMascotStyle.cat => 'Neko Companion',
    AiMascotStyle.dog => 'Pup Companion',
    AiMascotStyle.astral => 'Astral Explorer',
  };

  String get roleTag => switch (this) {
    AiMascotStyle.classic => 'CLASSIC 3D',
    AiMascotStyle.cat => 'FELINE 3D',
    AiMascotStyle.dog => 'CANINE 3D',
    AiMascotStyle.astral => 'COSMIC 3D',
  };

  String get tagline => switch (this) {
    AiMascotStyle.classic => 'Calm everyday care & wellness guide',
    AiMascotStyle.cat => 'Gentle feline-friendly assistant',
    AiMascotStyle.dog => 'Playful guide for routines & training',
    AiMascotStyle.astral => 'Curious helper for deep pet questions',
  };

  /// Harmonized Clinical Herbarium accent for [brightness].
  Color accentFor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      AiMascotStyle.classic =>
        isDark ? const Color(0xFF5CC4A0) : const Color(0xFF0F4C3A),
      AiMascotStyle.cat =>
        isDark ? const Color(0xFFE69982) : const Color(0xFFB85D43),
      AiMascotStyle.dog =>
        isDark ? const Color(0xFFE0BA68) : const Color(0xFF9A6F22),
      AiMascotStyle.astral =>
        isDark ? const Color(0xFF74B3EB) : const Color(0xFF1E4E79),
    };
  }

  /// Luminous visor-eye glow matched to each companion.
  Color visorGlowFor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      AiMascotStyle.classic =>
        isDark ? const Color(0xFF7BE3BF) : const Color(0xFF4CD6A8),
      AiMascotStyle.cat =>
        isDark ? const Color(0xFFF6B09A) : const Color(0xFFF4977E),
      AiMascotStyle.dog =>
        isDark ? const Color(0xFFF3CF7A) : const Color(0xFFF2C14E),
      AiMascotStyle.astral =>
        isDark ? const Color(0xFF92C8F9) : const Color(0xFF69B3F5),
    };
  }

  /// Tonal container surface paired with [accentFor].
  Color containerFor(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    return switch (this) {
      AiMascotStyle.classic =>
        isDark ? const Color(0xFF132B23) : const Color(0xFFDCEBE4),
      AiMascotStyle.cat =>
        isDark ? const Color(0xFF341F19) : const Color(0xFFF6E3DC),
      AiMascotStyle.dog =>
        isDark ? const Color(0xFF33270F) : const Color(0xFFF3E7C9),
      AiMascotStyle.astral =>
        isDark ? const Color(0xFF152536) : const Color(0xFFD8E6F2),
    };
  }

  List<String> get greetings => switch (this) {
    AiMascotStyle.classic => [
      'Hi! Need pet care tips?',
      'Ask about vaccines or diet.',
      'Ready to help your companion!',
    ],
    AiMascotStyle.cat => [
      'Hello! Ready to help.',
      'Purr-fect day for a check-in.',
      'Any care questions today?',
    ],
    AiMascotStyle.dog => [
      'Woof! Ready to assist.',
      'Let’s plan today’s walk.',
      'Happy to help anytime!',
    ],
    AiMascotStyle.astral => [
      'Greetings! What’s new?',
      'Let’s explore care insights.',
      'Ask me anything about pets.',
    ],
  };

  IconData get emoteIcon => switch (this) {
    AiMascotStyle.classic => Icons.auto_awesome_rounded,
    AiMascotStyle.cat => Icons.pets_rounded,
    AiMascotStyle.dog => Icons.favorite_rounded,
    AiMascotStyle.astral => Icons.explore_rounded,
  };
}

/// Lightweight compatibility notifier kept in sync with [mascotStyleProvider]
/// for stateless child bubbles that don't hold a [WidgetRef].
class MascotChangeNotifier extends ChangeNotifier {
  static final MascotChangeNotifier instance = MascotChangeNotifier._();
  MascotChangeNotifier._();

  AiMascotStyle currentStyle = AiMascotStyle.classic;
  final ValueNotifier<bool> isStudioOpen = ValueNotifier<bool>(false);

  void notifyStyleChanged(AiMascotStyle style) {
    currentStyle = style;
    notifyListeners();
  }
}

/// Theme-synced Clinical Herbarium bottom sheet for previewing & switching
/// between the 4 live animated sculpted 3D AI companions.
Future<void> showAiMascotSwitcherModal(
  BuildContext context, {
  required AiMascotStyle currentStyle,
  required ValueChanged<AiMascotStyle> onSelect,
}) async {
  unawaited(HapticFeedback.mediumImpact());
  MascotChangeNotifier.instance.isStudioOpen.value = true;
  try {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) =>
          _MascotSwitcherSheet(initialStyle: currentStyle, onApply: onSelect),
    );
  } finally {
    MascotChangeNotifier.instance.isStudioOpen.value = false;
  }
}

class _MascotSwitcherSheet extends StatefulWidget {
  const _MascotSwitcherSheet({
    required this.initialStyle,
    required this.onApply,
  });

  final AiMascotStyle initialStyle;
  final ValueChanged<AiMascotStyle> onApply;

  @override
  State<_MascotSwitcherSheet> createState() => _MascotSwitcherSheetState();
}

class _MascotSwitcherSheetState extends State<_MascotSwitcherSheet> {
  late AiMascotStyle _draftStyle = widget.initialStyle;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final brightness = Theme.of(context).brightness;
    final draftAccent = _draftStyle.accentFor(brightness);
    final draftContainer = _draftStyle.containerFor(brightness);

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.xxxl),
        ),
        border: Border(
          top: BorderSide(color: scheme.outlineVariant.withValues(alpha: 0.45)),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.16),
            blurRadius: 28,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm + 4,
        AppSpacing.lg,
        context.viewPadding.bottom + AppSpacing.lg,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                  borderRadius: AppRadius.brPill,
                ),
              ),
            ),
            AppSpacing.vGapMd,

            // Header matching Clinical Herbarium sheets
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: draftContainer,
                          borderRadius: AppRadius.brPill,
                        ),
                        child: Text(
                          'AI COMPANION STUDIO',
                          style: AppTypography.mono(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                            color: draftAccent,
                          ),
                        ),
                      ),
                      AppSpacing.vGapSm,
                      Text(
                        'Choose your 3D guide',
                        style: context.textTheme.headlineSmall?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: AppTypography.semiBold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Drag the preview to tilt & make it look around. Syncs everywhere.',
                        style: context.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 20),
                  tooltip: 'Close',
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHigh,
                    foregroundColor: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            AppSpacing.vGapMd,

            // Interactive Live 3D Character Preview Stage
            AnimatedContainer(
              duration: AppDurations.medium2,
              curve: AppDurations.standard,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.lg,
              ),
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.25),
                  radius: 1.0,
                  colors: [
                    draftContainer.withValues(alpha: 0.92),
                    scheme.surfaceContainerLow,
                  ],
                ),
                borderRadius: AppRadius.brSection,
                border: Border.all(color: draftAccent.withValues(alpha: 0.28)),
              ),
              child: Column(
                children: [
                  MascotOrb3D(
                    style: _draftStyle,
                    size: 122,
                    interactiveTilt: true,
                    showShadow: true,
                    showOrbitRing: false,
                  ),
                  AppSpacing.vGapSm,
                  AnimatedSwitcher(
                    duration: AppDurations.short4,
                    switchInCurve: AppDurations.standard,
                    child: Column(
                      key: ValueKey(_draftStyle),
                      children: [
                        Text(
                          _draftStyle.displayName,
                          style: context.textTheme.titleMedium?.copyWith(
                            fontWeight: AppTypography.bold,
                            color: scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '"${_draftStyle.greetings.first}"',
                          style: context.textTheme.bodySmall?.copyWith(
                            color: draftAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            AppSpacing.vGapMd,

            // 2×2 Companion Selection Grid
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.sm + 2,
              crossAxisSpacing: AppSpacing.sm + 2,
              childAspectRatio: 0.92,
              physics: const NeverScrollableScrollPhysics(),
              children: AiMascotStyle.values.map((style) {
                final isSelected = _draftStyle == style;
                final accent = style.accentFor(brightness);
                final container = style.containerFor(brightness);

                return Material(
                  color: isSelected
                      ? container.withValues(alpha: 0.65)
                      : scheme.surfaceContainerLowest,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.brLg,
                    side: BorderSide(
                      color: isSelected
                          ? accent
                          : scheme.outlineVariant.withValues(alpha: 0.45),
                      width: isSelected ? 1.8 : 1.0,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() => _draftStyle = style);
                    },
                    child: Padding(
                      padding: const EdgeInsets.all(AppSpacing.sm + 2),
                      child: Stack(
                        children: [
                          if (isSelected)
                            Positioned(
                              top: 0,
                              right: 0,
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: accent,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  Icons.check_rounded,
                                  size: 14,
                                  color: scheme.surface,
                                ),
                              ),
                            ),
                          Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                MascotOrb3D(
                                  style: style,
                                  size: 62,
                                  interactiveTilt: false,
                                  showShadow: false,
                                  showOrbitRing: false,
                                  animateAmbient: isSelected,
                                ),
                                AppSpacing.vGapSm,
                                Text(
                                  style.displayName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: context.textTheme.labelLarge?.copyWith(
                                    fontWeight: isSelected
                                        ? AppTypography.bold
                                        : AppTypography.semiBold,
                                    color: scheme.onSurface,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  style.tagline,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: context.textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                    fontSize: 10.5,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            AppSpacing.vGapLg,

            // Primary Apply Action
            FilledButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                widget.onApply(_draftStyle);
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.check_rounded, size: 18),
              label: Text('Use ${_draftStyle.displayName}'),
              style: FilledButton.styleFrom(
                backgroundColor: draftAccent,
                foregroundColor: brightness == Brightness.dark
                    ? scheme.surface
                    : Colors.white,
                minimumSize: const Size.fromHeight(48),
                shape: const RoundedRectangleBorder(
                  borderRadius: AppRadius.brMd,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Static miniature sculpted 3D mascot head badge for chat message rows
/// (zero animation tickers inside scrolling lists, live-synced on switch).
class SculptedMascotAvatar extends StatelessWidget {
  const SculptedMascotAvatar({
    this.style,
    this.size = 24,
    super.key,
  });

  final AiMascotStyle? style;
  final double size;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final brass = Theme.of(context).colorScheme.tertiary;

    return ListenableBuilder(
      listenable: MascotChangeNotifier.instance,
      builder: (context, _) {
        final effectiveStyle =
            style ?? MascotChangeNotifier.instance.currentStyle;
        final accent = effectiveStyle.accentFor(brightness);
        final container = effectiveStyle.containerFor(brightness);
        final glow = effectiveStyle.visorGlowFor(brightness);

        return Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: container,
            border: Border.all(
              color: accent.withValues(alpha: 0.45),
              width: 1.0,
            ),
          ),
          child: CustomPaint(
            size: Size.square(size),
            painter: _SculptedMascot3DPainter(
              style: effectiveStyle,
              accent: accent,
              container: container,
              visorGlow: glow,
              brass: brass,
              isDark: brightness == Brightness.dark,
              floatPhase: 0.0,
              wavePhase: 0.0,
              orbitPhase: 0.35,
              blinkFactor: 0.0,
              expression: _MascotExpression.happy,
              lookOffset: Offset.zero,
              burstProgress: 0.0,
              showShadow: false,
              showHaloAura: false,
              bustOnly: true,
            ),
          ),
        );
      },
    );
  }
}

enum _MascotExpression { happy, sparkle, love, attentive }

/// **MascotOrb3D** — renders a live, freestanding, ceramic-shaded sculpted 3D
/// AI companion with buttery-smooth overlapping-action animation:
/// - Dual-harmonic floating hover with breathing torso/head lag
/// - Smoothly articulated waving arm with organic wave bursts
/// - Style-specific physics (twisting Neko ears + tail, floppy Pup ears + wag,
///   springy Aero antenna bobble, depth-sorted Astral 3D halo ring + stars)
/// - Natural asymmetric blinking + 2.5D eye tracking toward pointer/drag tilt
/// - True interactive `Matrix4` 3D tilt parallax with `easeOutBack` spring reset
/// - Dynamic ground shadow, tap hop, 6-star sparkle burst, & 3D flip morph
class MascotOrb3D extends StatefulWidget {
  const MascotOrb3D({
    required this.style,
    required this.size,
    this.interactiveTilt = true,
    this.showShadow = true,
    this.showOrbitRing = false,
    this.animateAmbient = true,
    this.bustOnly = false,
    this.burstTrigger = 0,
    super.key,
  });

  final AiMascotStyle style;
  final double size;
  final bool interactiveTilt;
  final bool showShadow;
  final bool showOrbitRing;
  final bool animateAmbient;
  final bool bustOnly;
  final int burstTrigger;

  @override
  State<MascotOrb3D> createState() => _MascotOrb3DState();
}

class _MascotOrb3DState extends State<MascotOrb3D>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _waveCtrl;
  late final AnimationController _orbitCtrl;
  late final AnimationController _blinkCtrl;
  late final AnimationController _tapCtrl;
  late final AnimationController _tiltResetCtrl;

  Offset _dragTilt = Offset.zero;
  Offset _resetFrom = Offset.zero;
  bool _isHovered = false;
  int _expressionTick = 0;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
    );
    _waveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 8200),
    );
    _blinkCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 4200),
    );
    _tapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 680),
    );
    _tiltResetCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 560),
        )..addListener(() {
          final t = Curves.easeOutBack.transform(_tiltResetCtrl.value);
          setState(() {
            _dragTilt = Offset.lerp(_resetFrom, Offset.zero, t) ?? Offset.zero;
          });
        });

    if (widget.animateAmbient) {
      _floatCtrl.repeat();
      _waveCtrl.repeat();
      _orbitCtrl.repeat();
      _blinkCtrl.repeat();
    }
  }

  bool _reducedMotion = false;

  void _syncAmbientLoops() {
    final shouldRun = widget.animateAmbient && !_reducedMotion;
    if (shouldRun) {
      if (!_floatCtrl.isAnimating) _floatCtrl.repeat();
      if (!_waveCtrl.isAnimating) _waveCtrl.repeat();
      if (!_orbitCtrl.isAnimating) _orbitCtrl.repeat();
      if (!_blinkCtrl.isAnimating) _blinkCtrl.repeat();
    } else {
      _stopAmbient();
    }
  }

  void _stopAmbient() {
    _floatCtrl.stop();
    _waveCtrl.stop();
    _orbitCtrl.stop();
    _blinkCtrl.stop();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final nextReduced = AppDurations.prefersReducedMotion(context);
    if (nextReduced != _reducedMotion) {
      _reducedMotion = nextReduced;
    }
    _syncAmbientLoops();
  }

  @override
  void didUpdateWidget(covariant MascotOrb3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animateAmbient != widget.animateAmbient) {
      _syncAmbientLoops();
    }
    if (oldWidget.burstTrigger != widget.burstTrigger ||
        oldWidget.style != widget.style) {
      _expressionTick++;
      if (!_reducedMotion) {
        _tapCtrl.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _waveCtrl.dispose();
    _orbitCtrl.dispose();
    _blinkCtrl.dispose();
    _tapCtrl.dispose();
    _tiltResetCtrl.dispose();
    super.dispose();
  }

  void _updateTilt(Offset localDelta) {
    if (!widget.interactiveTilt) return;
    _tiltResetCtrl.stop();
    setState(() {
      _dragTilt = Offset(
        (_dragTilt.dx + localDelta.dx * 0.0085).clamp(-0.36, 0.36),
        (_dragTilt.dy - localDelta.dy * 0.0085).clamp(-0.28, 0.28),
      );
    });
  }

  void _springTiltBack() {
    if (!widget.interactiveTilt) return;
    _resetFrom = _dragTilt;
    _tiltResetCtrl.forward(from: 0.0);
  }

  /// Smooth asymmetric blink envelope (0 = open, 1 = closed) with an
  /// occasional gentle blink pause.
  double _computeBlink(double t) {
    if (t > 0.08 && t < 0.145) {
      final p = (t - 0.08) / 0.065;
      return math.sin(p * math.pi);
    }
    if (t > 0.62 && t < 0.675) {
      final p = (t - 0.62) / 0.055;
      return math.sin(p * math.pi);
    }
    if (t > 0.705 && t < 0.755) {
      final p = (t - 0.705) / 0.050;
      return math.sin(p * math.pi);
    }
    return 0.0;
  }

  _MascotExpression _resolveExpression(double tapT) {
    if (tapT > 0.01 && tapT < 0.99) {
      return _expressionTick.isEven
          ? _MascotExpression.sparkle
          : _MascotExpression.love;
    }
    if (_isHovered || _dragTilt.distance > 0.09) {
      return _MascotExpression.attentive;
    }
    return _MascotExpression.happy;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final reduced = AppDurations.prefersReducedMotion(context);
    final accent = widget.style.accentFor(brightness);
    final container = widget.style.containerFor(brightness);
    final visorGlow = widget.style.visorGlowFor(brightness);
    final brass = Theme.of(context).colorScheme.tertiary;
    final isDark = brightness == Brightness.dark;

    final size = widget.size;
    final canvasW = widget.bustOnly ? size : size * 1.12;
    final canvasH = widget.bustOnly ? size : size * 1.24;

    Widget character = AnimatedBuilder(
      animation: Listenable.merge([
        _floatCtrl,
        _waveCtrl,
        _orbitCtrl,
        _blinkCtrl,
        _tapCtrl,
      ]),
      builder: (context, _) {
        final active = !reduced && widget.animateAmbient;
        final floatPhase = active ? _floatCtrl.value * math.pi * 2 : 0.0;
        final wavePhase = active ? _waveCtrl.value * math.pi * 2 : 0.0;
        final orbitPhase = active ? _orbitCtrl.value * math.pi * 2 : 0.4;
        final blinkFactor = active ? _computeBlink(_blinkCtrl.value) : 0.0;
        final tapT = reduced ? 0.0 : _tapCtrl.value;

        // Smooth ambient 3D sway combined with interactive drag/hover tilt
        final ambientYaw = active ? math.sin(floatPhase) * 0.11 : 0.0;
        final ambientPitch = active ? math.cos(floatPhase * 0.9) * 0.045 : 0.0;
        final yaw = ambientYaw + _dragTilt.dx;
        final pitch = ambientPitch + _dragTilt.dy;

        // Micro-hop & gentle squash-stretch on tap/switch
        final hopY = tapT > 0.0 && tapT < 1.0
            ? -math.sin(tapT * math.pi) * (size * 0.15)
            : 0.0;
        final squish = tapT > 0.0 && tapT < 1.0
            ? 1.0 + math.sin(tapT * math.pi * 2.0) * 0.06 * (1.0 - tapT)
            : 1.0;

        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0022)
          ..rotateX(pitch)
          ..rotateY(yaw);

        final lookOffset = Offset(
          (yaw / 0.36).clamp(-1.0, 1.0),
          (-pitch / 0.28).clamp(-1.0, 1.0),
        );

        return Transform.translate(
          offset: Offset(0, hopY),
          child: Transform(
            alignment: Alignment.center,
            transform: matrix,
            child: Transform.scale(
              scaleX: squish,
              scaleY: 2.0 - squish,
              child: AnimatedSwitcher(
                duration: AppDurations.long1,
                switchInCurve: AppDurations.emphasizedDecelerate,
                switchOutCurve: AppDurations.emphasizedAccelerate,
                transitionBuilder: (child, animation) {
                  final spin = (1.0 - animation.value) * (math.pi / 2.2);
                  return FadeTransition(
                    opacity: animation,
                    child: Transform(
                      alignment: Alignment.center,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.002)
                        ..rotateY(spin),
                      child: ScaleTransition(
                        scale: Tween<double>(
                          begin: 0.84,
                          end: 1.0,
                        ).animate(animation),
                        child: child,
                      ),
                    ),
                  );
                },
                child: SizedBox(
                  key: ValueKey(widget.style),
                  width: canvasW,
                  height: canvasH,
                  child: CustomPaint(
                    size: Size(canvasW, canvasH),
                    painter: _SculptedMascot3DPainter(
                      style: widget.style,
                      accent: accent,
                      container: container,
                      visorGlow: visorGlow,
                      brass: brass,
                      isDark: isDark,
                      floatPhase: floatPhase,
                      wavePhase: wavePhase,
                      orbitPhase: orbitPhase,
                      blinkFactor: blinkFactor,
                      expression: _resolveExpression(tapT),
                      lookOffset: lookOffset,
                      burstProgress: tapT,
                      showShadow: widget.showShadow && !widget.bustOnly,
                      showHaloAura: widget.showOrbitRing && !widget.bustOnly,
                      bustOnly: widget.bustOnly,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

    if (widget.interactiveTilt) {
      character = GestureDetector(
        onPanUpdate: (d) => _updateTilt(d.delta),
        onPanEnd: (_) => _springTiltBack(),
        onPanCancel: _springTiltBack,
        child: MouseRegion(
          onEnter: (_) => setState(() => _isHovered = true),
          onHover: (e) {
            final halfW = canvasW / 2;
            final halfH = canvasH / 2;
            final nx = ((e.localPosition.dx - halfW) / halfW).clamp(-1.0, 1.0);
            final ny = ((e.localPosition.dy - halfH) / halfH).clamp(-1.0, 1.0);
            setState(() {
              _dragTilt = Offset(nx * 0.25, -ny * 0.18);
            });
          },
          onExit: (_) {
            setState(() => _isHovered = false);
            _springTiltBack();
          },
          child: character,
        ),
      );
    }

    return RepaintBoundary(child: character);
  }
}

/// High-craft ceramic-3D sculpted freestanding companion painter with
/// volumetric radial gradients, overlapping-action follow-through lag,
/// depth-sorted ears/tails/halo, articulated smooth arm waving, natural
/// blinking, 2.5D visor eye tracking, and sparkle bursts.
class _SculptedMascot3DPainter extends CustomPainter {
  _SculptedMascot3DPainter({
    required this.style,
    required this.accent,
    required this.container,
    required this.visorGlow,
    required this.brass,
    required this.isDark,
    required this.floatPhase,
    required this.wavePhase,
    required this.orbitPhase,
    required this.blinkFactor,
    required this.expression,
    required this.lookOffset,
    required this.burstProgress,
    required this.showShadow,
    required this.showHaloAura,
    required this.bustOnly,
  });

  final AiMascotStyle style;
  final Color accent;
  final Color container;
  final Color visorGlow;
  final Color brass;
  final bool isDark;
  final double floatPhase;
  final double wavePhase;
  final double orbitPhase;
  final double blinkFactor;
  final _MascotExpression expression;
  final Offset lookOffset;
  final double burstProgress;
  final bool showShadow;
  final bool showHaloAura;
  final bool bustOnly;

  // Ceramic pearl-ivory body tones harmonized with Light & Dark themes
  Color get _shellLight =>
      isDark ? const Color(0xFFF3F6F4) : const Color(0xFFFFFEFB);
  Color get _shellMid =>
      isDark ? const Color(0xFFD5DDD8) : const Color(0xFFECE9DF);
  Color get _shellShade => Color.lerp(
    isDark ? const Color(0xFF8C9B95) : const Color(0xFFC2BFB3),
    accent,
    0.22,
  )!;
  Color get _visorTop => const Color(0xFF152023);
  Color get _visorBottom => const Color(0xFF0A1012);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w * 0.50;

    if (bustOnly) {
      _paintBustOnly(canvas, w, h, cx);
      return;
    }

    // Dual-harmonic organic float + overlapping follow-through lag
    final bodyBob =
        math.sin(floatPhase) * (h * 0.036) +
        math.sin(floatPhase * 2.0) * (h * 0.008);
    final headBob =
        math.sin(floatPhase - 0.36) * (h * 0.042) +
        math.sin((floatPhase - 0.36) * 2.0) * (h * 0.008);
    final earLag = math.sin(floatPhase - 0.72);
    final breathe = 1.0 + math.sin(floatPhase + 0.6) * 0.022;

    // Gentle organic head tilt synchronized with float sway
    final headTilt = math.sin(floatPhase - 0.25) * 0.065 + lookOffset.dx * 0.07;

    // 1. Soft background aura & optional delicate orbiting sparkle track
    if (showHaloAura) {
      _paintAmbientAura(canvas, Offset(cx, h * 0.48 + bodyBob * 0.4), w * 0.42);
    }

    // 2. Refined dual-layer soft grounded shadow (no blur filter cost!)
    if (showShadow) {
      final lift = (-bodyBob / (h * 0.045)).clamp(-1.0, 1.0);
      final shScale = (1.0 - lift * 0.22).clamp(0.72, 1.16);
      final shAlpha = (isDark ? 0.42 : 0.22) - lift * 0.05;
      final clampedAlpha = shAlpha.clamp(0.10, 0.48);

      // Soft outer ambient grounding wash
      final wideRect = Rect.fromCenter(
        center: Offset(cx, h * 0.915),
        width: w * 0.62 * shScale,
        height: h * 0.125 * shScale,
      );
      canvas.drawOval(
        wideRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.black.withValues(alpha: clampedAlpha * 0.55),
              accent.withValues(alpha: clampedAlpha * 0.22),
              Colors.transparent,
            ],
            stops: const [0.0, 0.50, 1.0],
          ).createShader(wideRect),
      );

      // Tighter core contact shadow directly beneath the torso
      final coreRect = Rect.fromCenter(
        center: Offset(cx, h * 0.912),
        width: w * 0.36 * shScale,
        height: h * 0.064 * shScale,
      );
      canvas.drawOval(
        coreRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              Colors.black.withValues(alpha: clampedAlpha),
              Colors.transparent,
            ],
          ).createShader(coreRect),
      );
    }

    // 3. Back-layer tails (Neko & Pup) for genuine 3D depth
    if (style == AiMascotStyle.cat) {
      _paintCatTail(canvas, Offset(cx, h * 0.74 + bodyBob), w, h);
    } else if (style == AiMascotStyle.dog) {
      _paintDogTail(canvas, Offset(cx, h * 0.74 + bodyBob), w, h);
    }

    // 4. Sculpted floating torso & chest core
    _paintTorso(canvas, Offset(cx, h * 0.715 + bodyBob), w, h, breathe);

    // 5. Left balancing arm
    final leftSway = math.sin(floatPhase - 0.5) * 0.14;
    _paintArm(
      canvas,
      pivot: Offset(cx - w * 0.225, h * 0.655 + bodyBob),
      angle: 0.42 + leftSway,
      length: h * 0.19,
      thickness: w * 0.095,
      isLeft: true,
    );

    // 6. Right smoothly waving articulated arm (organic happy wave arc!)
    final wavePrimary = math.sin(wavePhase);
    final waveDouble = math.sin(wavePhase * 2.0 + 0.4);
    final waveBoost = burstProgress > 0.01 && burstProgress < 0.99
        ? math.sin(burstProgress * math.pi) * 0.42
        : 0.0;
    final rightAngle =
        -1.08 + wavePrimary * 0.34 + waveDouble * 0.10 - waveBoost;
    _paintArm(
      canvas,
      pivot: Offset(cx + w * 0.225, h * 0.650 + bodyBob),
      angle: rightAngle,
      length: h * 0.205,
      thickness: w * 0.098,
      isLeft: false,
    );

    // 7. Soft contact shadow directly under chin for floating separation
    final chinShadowRect = Rect.fromCenter(
      center: Offset(cx, h * 0.605 + bodyBob),
      width: w * 0.28,
      height: h * 0.045,
    );
    canvas.drawOval(
      chinShadowRect,
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.30 : 0.13)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.025),
    );

    // 8. Head assembly (rotates gently around neck pivot with follow-through)
    final headCenter = Offset(cx, h * 0.385 + headBob);
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy + h * 0.12);
    canvas.rotate(headTilt);
    canvas.translate(-headCenter.dx, -(headCenter.dy + h * 0.12));

    // Back half of Astral 3D celestial ring
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(canvas, headCenter, w, h, frontHalf: false);
    }

    // Ears / Antenna behind helmet rim
    switch (style) {
      case AiMascotStyle.classic:
        _paintAeroAntenna(canvas, headCenter, w, h, earLag);
        _paintSidePods(canvas, headCenter, w, h);
      case AiMascotStyle.cat:
        _paintCatEars(canvas, headCenter, w, h, earLag);
      case AiMascotStyle.dog:
        _paintSidePods(canvas, headCenter, w, h, subtle: true);
        _paintDogEars(canvas, headCenter, w, h, earLag);
      case AiMascotStyle.astral:
        _paintSidePods(canvas, headCenter, w, h);
    }

    // Sculpted 3D ceramic helmet + obsidian visor + expressive living face
    _paintHelmet(canvas, headCenter, w * 0.62, h * 0.39);
    _paintVisorAndFace(
      canvas,
      center: Offset(
        headCenter.dx + lookOffset.dx * w * 0.018,
        headCenter.dy + h * 0.014 - lookOffset.dy * h * 0.012,
      ),
      visorW: w * 0.465,
      visorH: h * 0.242,
    );

    // Front half of Astral 3D celestial ring (true depth sorting!)
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(canvas, headCenter, w, h, frontHalf: true);
    }

    canvas.restore();

    // 9. Sparkle burst on tap / companion switch
    if (burstProgress > 0.01 && burstProgress < 0.99) {
      _paintSparkleBurst(canvas, Offset(cx, h * 0.46 + headBob), w * 0.44);
    }
  }

  void _paintBustOnly(Canvas canvas, double w, double h, double cx) {
    final headCenter = Offset(cx, h * 0.56);
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(canvas, headCenter, w * 1.15, h * 1.15, frontHalf: false);
    }
    switch (style) {
      case AiMascotStyle.classic:
        _paintAeroAntenna(canvas, headCenter, w * 1.1, h * 1.05, 0.0);
      case AiMascotStyle.cat:
        _paintCatEars(canvas, headCenter, w * 1.18, h * 1.18, 0.0);
      case AiMascotStyle.dog:
        _paintDogEars(canvas, headCenter, w * 1.15, h * 1.15, 0.0);
      case AiMascotStyle.astral:
        break;
    }
    _paintHelmet(canvas, headCenter, w * 0.72, h * 0.52);
    _paintVisorAndFace(
      canvas,
      center: Offset(headCenter.dx, headCenter.dy + h * 0.015),
      visorW: w * 0.54,
      visorH: h * 0.31,
    );
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(canvas, headCenter, w * 1.15, h * 1.15, frontHalf: true);
    }
  }

  void _paintAmbientAura(Canvas canvas, Offset center, double radius) {
    final auraRect = Rect.fromCircle(center: center, radius: radius * 1.08);
    canvas.drawCircle(
      center,
      radius * 1.08,
      Paint()
        ..shader = RadialGradient(
          colors: [
            accent.withValues(alpha: isDark ? 0.24 : 0.14),
            accent.withValues(alpha: 0.0),
          ],
        ).createShader(auraRect),
    );

    // Subtle botanical collar arc + orbiting 4-point sparkle star
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = accent.withValues(alpha: 0.16),
    );
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      orbitPhase - math.pi / 2,
      math.pi * 0.62,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: 0.55),
    );

    final starPos = Offset(
      center.dx + math.cos(orbitPhase - math.pi / 2) * radius,
      center.dy + math.sin(orbitPhase - math.pi / 2) * radius,
    );
    final twinkle = 0.80 + 0.20 * math.sin(orbitPhase * 3.0);
    _drawFourPointStar(canvas, starPos, radius * 0.13 * twinkle, brass);
  }

  void _paintTorso(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    double breathe,
  ) {
    final tw = w * 0.40 * breathe;
    final th = h * 0.245 * breathe;
    final rect = Rect.fromCenter(center: center, width: tw, height: th);

    final bodyPath = Path()
      ..moveTo(rect.left + tw * 0.14, rect.top + th * 0.05)
      ..cubicTo(
        rect.left + tw * 0.32,
        rect.top - th * 0.04,
        rect.right - tw * 0.32,
        rect.top - th * 0.04,
        rect.right - tw * 0.14,
        rect.top + th * 0.05,
      )
      ..cubicTo(
        rect.right + tw * 0.07,
        rect.top + th * 0.36,
        rect.right - tw * 0.02,
        rect.bottom + th * 0.02,
        cx(rect),
        rect.bottom,
      )
      ..cubicTo(
        rect.left + tw * 0.02,
        rect.bottom + th * 0.02,
        rect.left - tw * 0.07,
        rect.top + th * 0.36,
        rect.left + tw * 0.14,
        rect.top + th * 0.05,
      )
      ..close();

    // Soft outer contact shadow
    canvas.drawPath(
      bodyPath.shift(Offset(0, h * 0.015)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.28 : 0.10)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, w * 0.03),
    );

    // Volumetric ceramic fill
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.38, -0.45),
          radius: 1.05,
          colors: [_shellLight, _shellMid, _shellShade],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(rect),
    );

    // Subtle botanical collar ring trim across chest top
    canvas.drawArc(
      Rect.fromCenter(
        center: Offset(center.dx, rect.top + th * 0.12),
        width: tw * 0.72,
        height: th * 0.24,
      ),
      0.15,
      math.pi - 0.30,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.8, w * 0.022)
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: 0.72),
    );

    // Chest power emblem with soft luminous glow
    final coreCenter = Offset(center.dx, center.dy + th * 0.04);
    final pulse = 0.85 + 0.15 * math.sin(floatPhase * 1.4);
    final coreR = tw * 0.18 * pulse;
    canvas.drawCircle(
      coreCenter,
      coreR * 1.6,
      Paint()
        ..shader = RadialGradient(
          colors: [
            visorGlow.withValues(alpha: 0.45),
            visorGlow.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: coreCenter, radius: coreR * 1.6)),
    );
    canvas.drawCircle(
      coreCenter,
      coreR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [visorGlow, accent],
        ).createShader(Rect.fromCircle(center: coreCenter, radius: coreR)),
    );
    _drawFourPointStar(
      canvas,
      coreCenter,
      coreR * 0.62,
      Colors.white.withValues(alpha: 0.92),
    );

    // Fine rim stroke
    canvas.drawPath(
      bodyPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, w * 0.008)
        ..color = Colors.white.withValues(alpha: isDark ? 0.26 : 0.65),
    );
  }

  double cx(Rect r) => r.center.dx;

  void _paintArm(
    Canvas canvas, {
    required Offset pivot,
    required double angle,
    required double length,
    required double thickness,
    required bool isLeft,
  }) {
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(angle);

    final armRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(0, length * 0.52),
        width: thickness,
        height: length,
      ),
      Radius.circular(thickness * 0.55),
    );

    // Subtle drop shadow
    canvas.drawRRect(
      armRect.shift(Offset(isLeft ? -1.5 : 1.5, 2.0)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.25 : 0.10)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
    );

    // Ceramic 3D capsule arm
    canvas.drawRRect(
      armRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_shellLight, _shellMid, _shellShade],
          stops: const [0.0, 0.55, 1.0],
        ).createShader(armRect.outerRect),
    );

    // Colored cuff/mitten tip
    final cuffCenter = Offset(0, length * 0.80);
    canvas.drawCircle(
      cuffCenter,
      thickness * 0.42,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.3, -0.3),
          colors: [
            Color.lerp(accent, Colors.white, 0.32)!,
            accent,
          ],
        ).createShader(
          Rect.fromCircle(center: cuffCenter, radius: thickness * 0.42),
        ),
    );

    // Tiny glossy highlight streak along the arm
    canvas.drawLine(
      Offset(-thickness * 0.22, length * 0.18),
      Offset(-thickness * 0.22, length * 0.56),
      Paint()
        ..strokeWidth = thickness * 0.14
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.52),
    );

    canvas.restore();
  }

  void _paintCatTail(Canvas canvas, Offset base, double w, double h) {
    final swish = math.sin(floatPhase * 1.15 - 0.8);
    final start = Offset(base.dx - w * 0.14, base.dy + h * 0.05);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        start.dx - w * 0.22,
        start.dy + h * 0.04,
        start.dx - w * 0.27 + swish * w * 0.06,
        start.dy - h * 0.10,
        start.dx - w * 0.19 + swish * w * 0.09,
        start.dy - h * 0.16,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.058
        ..strokeCap = StrokeCap.round
        ..color = accent,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.022
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  void _paintDogTail(Canvas canvas, Offset base, double w, double h) {
    final wag = math.sin(wavePhase * 1.45) * 0.28;
    canvas.save();
    canvas.translate(base.dx - w * 0.15, base.dy + h * 0.03);
    canvas.rotate(-0.68 + wag);
    final tailRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(-w * 0.08, -h * 0.02),
        width: w * 0.18,
        height: w * 0.078,
      ),
      Radius.circular(w * 0.05),
    );
    canvas.drawRRect(
      tailRect,
      Paint()
        ..shader = LinearGradient(
          colors: [_shellLight, accent],
        ).createShader(tailRect.outerRect),
    );
    canvas.restore();
  }

  void _paintSidePods(
    Canvas canvas,
    Offset headCenter,
    double w,
    double h, {
    bool subtle = false,
  }) {
    final podW = w * (subtle ? 0.065 : 0.085);
    final podH = h * (subtle ? 0.10 : 0.145);
    for (final side in [-1.0, 1.0]) {
      final podRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(
            headCenter.dx + side * w * 0.32,
            headCenter.dy + h * 0.015,
          ),
          width: podW,
          height: podH,
        ),
        Radius.circular(podW * 0.55),
      );
      canvas.drawRRect(
        podRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(accent, Colors.white, 0.25)!,
              accent,
            ],
          ).createShader(podRect.outerRect),
      );
    }
  }

  void _paintAeroAntenna(
    Canvas canvas,
    Offset headCenter,
    double w,
    double h,
    double lag,
  ) {
    final stemBase = Offset(headCenter.dx, headCenter.dy - h * 0.18);
    final bobX = lag * w * 0.042;
    final stemTop = Offset(stemBase.dx + bobX, stemBase.dy - h * 0.095);

    canvas.drawLine(
      stemBase,
      stemTop,
      Paint()
        ..strokeWidth = math.max(2.0, w * 0.025)
        ..strokeCap = StrokeCap.round
        ..color = _shellShade,
    );

    final orbR = w * 0.056;
    canvas.drawCircle(
      stemTop,
      orbR * 1.9,
      Paint()
        ..shader = RadialGradient(
          colors: [
            visorGlow.withValues(alpha: 0.45),
            visorGlow.withValues(alpha: 0.0),
          ],
        ).createShader(Rect.fromCircle(center: stemTop, radius: orbR * 1.9)),
    );
    canvas.drawCircle(
      stemTop,
      orbR,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.35, -0.35),
          colors: [Colors.white, visorGlow, accent],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(Rect.fromCircle(center: stemTop, radius: orbR)),
    );
  }

  void _paintCatEars(
    Canvas canvas,
    Offset headCenter,
    double w,
    double h,
    double lag,
  ) {
    for (final side in [-1.0, 1.0]) {
      final twitch = side < 0 ? lag * 0.06 : -lag * 0.04;
      canvas.save();
      final base = Offset(
        headCenter.dx + side * w * 0.21,
        headCenter.dy - h * 0.145,
      );
      canvas.translate(base.dx, base.dy);
      canvas.rotate(side * 0.24 + twitch);

      final outer = Path()
        ..moveTo(-w * 0.085, h * 0.03)
        ..quadraticBezierTo(-w * 0.015, -h * 0.125, w * 0.012, -h * 0.125)
        ..quadraticBezierTo(w * 0.055, -h * 0.120, w * 0.085, h * 0.03)
        ..close();

      canvas.drawPath(
        outer,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [_shellLight, _shellMid, _shellShade],
          ).createShader(outer.getBounds()),
      );

      final inner = Path()
        ..moveTo(-w * 0.044, h * 0.012)
        ..quadraticBezierTo(0, -h * 0.075, w * 0.006, -h * 0.075)
        ..quadraticBezierTo(w * 0.025, -h * 0.072, w * 0.044, h * 0.012)
        ..close();
      canvas.drawPath(
        inner,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(visorGlow, Colors.white, 0.25)!,
              accent,
            ],
          ).createShader(inner.getBounds()),
      );

      canvas.restore();
    }
  }

  void _paintDogEars(
    Canvas canvas,
    Offset headCenter,
    double w,
    double h,
    double lag,
  ) {
    for (final side in [-1.0, 1.0]) {
      final bounce = side * lag * 0.07;
      canvas.save();
      final hinge = Offset(
        headCenter.dx + side * w * 0.265,
        headCenter.dy - h * 0.095,
      );
      canvas.translate(hinge.dx, hinge.dy);
      canvas.rotate(side * 0.42 + bounce);

      final earRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(side * w * 0.032, h * 0.088),
          width: w * 0.135,
          height: h * 0.215,
        ),
        Radius.circular(w * 0.075),
      );
      canvas.drawRRect(
        earRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(accent, _shellLight, 0.28)!,
              accent,
            ],
          ).createShader(earRect.outerRect),
      );
      // Soft glossy curve
      canvas.drawLine(
        Offset(side * w * 0.01, h * 0.035),
        Offset(side * w * 0.025, h * 0.135),
        Paint()
          ..strokeWidth = w * 0.016
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: 0.35),
      );
      canvas.restore();
    }
  }

  void _paintAstralRing(
    Canvas canvas,
    Offset headCenter,
    double w,
    double h, {
    required bool frontHalf,
  }) {
    final ringCenter = Offset(headCenter.dx, headCenter.dy - h * 0.185);
    final ringRect = Rect.fromCenter(
      center: ringCenter,
      width: w * 0.66,
      height: h * 0.125,
    );

    canvas.save();
    canvas.translate(ringCenter.dx, ringCenter.dy);
    canvas.rotate(-0.14 + math.sin(floatPhase) * 0.04);
    canvas.translate(-ringCenter.dx, -ringCenter.dy);

    final start = frontHalf ? 0.08 : math.pi;
    final sweep = frontHalf ? math.pi - 0.16 : math.pi;
    canvas.drawArc(
      ringRect,
      start,
      sweep,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(2.6, w * 0.038)
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            visorGlow.withValues(alpha: frontHalf ? 0.95 : 0.45),
            brass.withValues(alpha: frontHalf ? 0.95 : 0.42),
            accent.withValues(alpha: frontHalf ? 0.92 : 0.42),
          ],
        ).createShader(ringRect),
    );

    // Orbiting mini star along the front arc
    if (frontHalf) {
      final t = (orbitPhase / (math.pi * 2)) % 1.0;
      final angle = t * math.pi;
      final starPos = Offset(
        ringCenter.dx + math.cos(angle) * (ringRect.width * 0.5),
        ringCenter.dy + math.sin(angle) * (ringRect.height * 0.5),
      );
      _drawFourPointStar(canvas, starPos, w * 0.052, brass);
    }

    canvas.restore();
  }

  void _paintHelmet(
    Canvas canvas,
    Offset center,
    double width,
    double height,
  ) {
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    final helmet = RRect.fromRectAndRadius(rect, Radius.circular(height * 0.46));

    // Soft floating depth shadow
    canvas.drawRRect(
      helmet.shift(Offset(0, height * 0.07)),
      Paint()
        ..color = Colors.black.withValues(alpha: isDark ? 0.36 : 0.14)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, width * 0.065),
    );

    // Sculpted pearl-ceramic 3D shell
    canvas.drawRRect(
      helmet,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-0.40, -0.52),
          radius: 1.15,
          colors: [_shellLight, _shellMid, _shellShade],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );

    // Subtle colored top-edge rim sheen
    canvas.drawRRect(
      helmet,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, width * 0.014)
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.90),
            accent.withValues(alpha: 0.32),
            accent.withValues(alpha: 0.65),
          ],
        ).createShader(rect),
    );

    // Glossy crown highlight crescent
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(center.dx - width * 0.16, center.dy - height * 0.34),
        width: width * 0.34,
        height: height * 0.11,
      ),
      Paint()..color = Colors.white.withValues(alpha: 0.62),
    );
  }

  void _paintVisorAndFace(
    Canvas canvas, {
    required Offset center,
    required double visorW,
    required double visorH,
  }) {
    final rect = Rect.fromCenter(center: center, width: visorW, height: visorH);
    final visor = RRect.fromRectAndRadius(rect, Radius.circular(visorH * 0.42));

    // Recessed obsidian glass bezel
    canvas.drawRRect(
      visor,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_visorTop, _visorBottom],
        ).createShader(rect),
    );

    // Subtle colored internal rim glow
    canvas.drawRRect(
      visor,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, visorW * 0.022)
        ..color = visorGlow.withValues(alpha: 0.35),
    );

    canvas.save();
    canvas.clipRRect(visor);

    // 2.5D eye-tracking shift inside the visor glass
    final faceShift = Offset(
      lookOffset.dx * visorW * 0.11,
      -lookOffset.dy * visorH * 0.10,
    );
    final fc = center + faceShift;
    final eyeDx = visorW * 0.22;
    final eyeY = fc.dy - visorH * 0.05;
    final eyeOpen = (1.0 - blinkFactor).clamp(0.08, 1.0);

    // Rosy glowing cheeks
    for (final side in [-1.0, 1.0]) {
      final cheek = Offset(fc.dx + side * visorW * 0.30, fc.dy + visorH * 0.18);
      canvas.drawOval(
        Rect.fromCenter(
          center: cheek,
          width: visorW * 0.15,
          height: visorH * 0.13,
        ),
        Paint()
          ..color = const Color(0xFFF28B82).withValues(alpha: 0.34)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, visorW * 0.03),
      );
    }

    // Expressive living vector eyes
    for (final side in [-1.0, 1.0]) {
      final ec = Offset(fc.dx + side * eyeDx, eyeY);
      if (expression == _MascotExpression.love && eyeOpen > 0.35) {
        _drawMiniHeart(canvas, ec, visorH * 0.17, const Color(0xFFFF7A8A));
      } else if (expression == _MascotExpression.sparkle && eyeOpen > 0.35) {
        _drawFourPointStar(canvas, ec, visorH * 0.20, visorGlow);
      } else if (eyeOpen < 0.28) {
        // Closed happy blink curve
        final blinkArc = Path()
          ..moveTo(ec.dx - visorW * 0.085, ec.dy + visorH * 0.02)
          ..quadraticBezierTo(
            ec.dx,
            ec.dy + visorH * 0.08,
            ec.dx + visorW * 0.085,
            ec.dy + visorH * 0.02,
          );
        canvas.drawPath(
          blinkArc,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.6, visorH * 0.08)
            ..strokeCap = StrokeCap.round
            ..color = visorGlow,
        );
      } else if (expression == _MascotExpression.happy) {
        // Friendly tall glowing pill eye with soft specular catchlight
        final eh = visorH * 0.30 * eyeOpen;
        final ew = visorW * 0.125;
        final eyeRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: ec, width: ew, height: eh),
          Radius.circular(ew * 0.55),
        );
        canvas.drawRRect(
          eyeRect,
          Paint()
            ..color = visorGlow.withValues(alpha: 0.42)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, ew * 0.4),
        );
        canvas.drawRRect(eyeRect, Paint()..color = visorGlow);
        canvas.drawCircle(
          Offset(ec.dx - ew * 0.18, ec.dy - eh * 0.22),
          ew * 0.22,
          Paint()..color = Colors.white.withValues(alpha: 0.90),
        );
      } else {
        // Attentive wide-eyed look tracking the cursor/drag
        final eh = visorH * 0.34 * eyeOpen;
        final ew = visorW * 0.135;
        final eyeRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: ec, width: ew, height: eh),
          Radius.circular(ew * 0.55),
        );
        canvas.drawRRect(
          eyeRect,
          Paint()
            ..color = visorGlow.withValues(alpha: 0.5)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, ew * 0.4),
        );
        canvas.drawRRect(eyeRect, Paint()..color = visorGlow);
        canvas.drawCircle(
          Offset(ec.dx - ew * 0.18, ec.dy - eh * 0.24),
          ew * 0.25,
          Paint()..color = Colors.white.withValues(alpha: 0.95),
        );
      }
    }

    // Sweet tiny smile curve (or cute cat 'w' mouth for Neko!)
    final mouthY = fc.dy + visorH * 0.19;
    final mouthPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, visorH * 0.055)
      ..strokeCap = StrokeCap.round
      ..color = visorGlow.withValues(alpha: 0.88);
    if (style == AiMascotStyle.cat) {
      final wPath = Path()
        ..moveTo(fc.dx - visorW * 0.075, mouthY)
        ..quadraticBezierTo(
          fc.dx - visorW * 0.036,
          mouthY + visorH * 0.08,
          fc.dx,
          mouthY + visorH * 0.01,
        )
        ..quadraticBezierTo(
          fc.dx + visorW * 0.036,
          mouthY + visorH * 0.08,
          fc.dx + visorW * 0.075,
          mouthY,
        );
      canvas.drawPath(wPath, mouthPaint);
    } else {
      final smile = Path()
        ..moveTo(fc.dx - visorW * 0.085, mouthY)
        ..quadraticBezierTo(
          fc.dx,
          mouthY + visorH * 0.11,
          fc.dx + visorW * 0.085,
          mouthY,
        );
      canvas.drawPath(smile, mouthPaint);
    }

    // Glossy diagonal curved visor glass reflection
    final glint = Path()
      ..moveTo(rect.left + visorW * 0.08, rect.top)
      ..lineTo(rect.left + visorW * 0.30, rect.top)
      ..lineTo(rect.left + visorW * 0.06, rect.bottom)
      ..lineTo(rect.left - visorW * 0.06, rect.bottom)
      ..close();
    canvas.drawPath(
      glint,
      Paint()..color = Colors.white.withValues(alpha: 0.10),
    );

    canvas.restore();
  }

  void _paintSparkleBurst(Canvas canvas, Offset center, double radius) {
    final fade = (1.0 - burstProgress).clamp(0.0, 1.0);
    const count = 6;
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + orbitPhase * 0.4;
      final dist = radius * (0.78 + burstProgress * 0.42);
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      _drawFourPointStar(
        canvas,
        pos,
        math.max(3.5, radius * 0.15) * fade,
        (i.isEven ? brass : visorGlow).withValues(alpha: fade),
      );
    }
  }

  void _drawFourPointStar(Canvas canvas, Offset c, double r, Color color) {
    final inner = r * 0.30;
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

  void _drawMiniHeart(Canvas canvas, Offset c, double r, Color color) {
    final path = Path()
      ..moveTo(c.dx, c.dy + r * 0.72)
      ..cubicTo(
        c.dx - r * 1.15,
        c.dy + r * 0.05,
        c.dx - r * 0.85,
        c.dy - r * 0.95,
        c.dx,
        c.dy - r * 0.25,
      )
      ..cubicTo(
        c.dx + r * 0.85,
        c.dy - r * 0.95,
        c.dx + r * 1.15,
        c.dy + r * 0.05,
        c.dx,
        c.dy + r * 0.72,
      )
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SculptedMascot3DPainter old) =>
      old.style != style ||
      old.floatPhase != floatPhase ||
      old.wavePhase != wavePhase ||
      old.orbitPhase != orbitPhase ||
      old.blinkFactor != blinkFactor ||
      old.expression != expression ||
      old.lookOffset != lookOffset ||
      old.burstProgress != burstProgress ||
      old.isDark != isDark ||
      old.accent != accent ||
      old.container != container ||
      old.visorGlow != visorGlow ||
      old.brass != brass ||
      old.showShadow != showShadow ||
      old.showHaloAura != showHaloAura ||
      old.bustOnly != bustOnly;
}

/// Dedicated stateless Hero shuttle that cross-morphs smoothly between
/// full-body and bust-only sculpted companions with zero nested [Hero]s or
/// controller resets.
class _MascotHeroShuttle extends StatelessWidget {
  const _MascotHeroShuttle({
    required this.style,
    required this.animation,
    required this.flightDirection,
    required this.fromBust,
    required this.toBust,
  });

  final AiMascotStyle style;
  final Animation<double> animation;
  final HeroFlightDirection flightDirection;
  final bool fromBust;
  final bool toBust;

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final accent = style.accentFor(brightness);
    final container = style.containerFor(brightness);
    final visorGlow = style.visorGlowFor(brightness);
    final brass = Theme.of(context).colorScheme.tertiary;
    final isDark = brightness == Brightness.dark;
    final curved = CurvedAnimation(
      parent: animation,
      curve: AppDurations.standard,
    );

    Widget paintPose(bool bust) {
      final w = bust ? 64.0 : 72.0;
      final h = bust ? 64.0 : 80.0;
      return FittedBox(
        fit: BoxFit.contain,
        child: SizedBox(
          width: w,
          height: h,
          child: CustomPaint(
            painter: _SculptedMascot3DPainter(
              style: style,
              accent: accent,
              container: container,
              visorGlow: visorGlow,
              brass: brass,
              isDark: isDark,
              floatPhase: 0.0,
              wavePhase: 0.25,
              orbitPhase: 0.35,
              blinkFactor: 0.0,
              expression: _MascotExpression.happy,
              lookOffset: Offset.zero,
              burstProgress: 0.0,
              showShadow: false,
              showHaloAura: false,
              bustOnly: bust,
            ),
          ),
        ),
      );
    }

    return Material(
      type: MaterialType.transparency,
      child: AnimatedBuilder(
        animation: curved,
        builder: (context, _) {
          final t = flightDirection == HeroFlightDirection.push
              ? curved.value
              : 1.0 - curved.value;
          if (fromBust == toBust) {
            return paintPose(toBust);
          }
          final bustOpacity = toBust ? t : 1.0 - t;
          final fullOpacity = 1.0 - bustOpacity;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (fullOpacity > 0.02)
                Opacity(
                  opacity: fullOpacity.clamp(0.0, 1.0),
                  child: paintPose(false),
                ),
              if (bustOpacity > 0.02)
                Opacity(
                  opacity: bustOpacity.clamp(0.0, 1.0),
                  child: paintPose(true),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Interactive **AiMascotCompanion** widget powered by [mascotStyleProvider].
///
/// Renders the smooth freestanding sculpted 3D companion with a soft grounded
/// shadow and zero outer ring or corner badge. Long-press (or the AI header
/// button) opens the Clinical Herbarium companion switcher studio.
class AiMascotCompanion extends ConsumerStatefulWidget {
  const AiMascotCompanion({
    this.size = 64,
    this.showSpeechBubble = false,
    this.showSwitcherBadge = false,
    this.isAppBarMode = false,
    this.enableHero = false,
    this.heroTag = 'ai-mascot-avatar-hero',
    this.onTap,
    super.key,
  });

  final double size;
  final bool showSpeechBubble;
  final bool showSwitcherBadge;
  final bool isAppBarMode;
  final bool enableHero;
  final String heroTag;
  final VoidCallback? onTap;

  @override
  ConsumerState<AiMascotCompanion> createState() => _AiMascotCompanionState();
}

class _AiMascotCompanionState extends ConsumerState<AiMascotCompanion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bubbleCtrl;
  late final Animation<double> _bubbleFade;
  late final Animation<Offset> _bubbleSlide;

  Timer? _initialTimer;
  Timer? _hideTimer;

  int _greetingIndex = 0;
  int _burstCount = 0;
  bool _pressed = false;

  @override
  void initState() {
    super.initState();
    _bubbleCtrl = AnimationController(
      vsync: this,
      duration: AppDurations.medium2,
    );
    _bubbleFade = CurvedAnimation(
      parent: _bubbleCtrl,
      curve: AppDurations.standard,
    );
    _bubbleSlide = Tween<Offset>(
      begin: const Offset(0.0, 0.25),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _bubbleCtrl, curve: Curves.easeOutBack));

    // Calm single welcome greeting once per mount (no repetitive 12s auto-hop).
    if (widget.showSpeechBubble && !widget.isAppBarMode) {
      _initialTimer = Timer(const Duration(milliseconds: 1600), () {
        if (mounted) _showGreeting();
      });
    }
  }

  @override
  void dispose() {
    _initialTimer?.cancel();
    _hideTimer?.cancel();
    _bubbleCtrl.dispose();
    super.dispose();
  }

  void _showGreeting() {
    final style = ref.read(mascotStyleProvider);
    setState(() {
      _greetingIndex = (_greetingIndex + 1) % style.greetings.length;
    });
    _bubbleCtrl.forward(from: 0.0);
    _hideTimer?.cancel();
    _hideTimer = Timer(const Duration(milliseconds: 3000), () {
      if (mounted) _bubbleCtrl.reverse();
    });
  }

  void _openSwitcher() {
    final current = ref.read(mascotStyleProvider);
    showAiMascotSwitcherModal(
      context,
      currentStyle: current,
      onSelect: (style) {
        ref.read(mascotStyleProvider.notifier).setStyle(style);
        if (mounted) {
          setState(() {
            _greetingIndex = 0;
            _burstCount++;
          });
          if (widget.showSpeechBubble && !widget.isAppBarMode) {
            _showGreeting();
          }
        }
      },
    );
  }

  Widget _wrapHero(Widget child, AiMascotStyle style, {required bool isBust}) {
    if (!widget.enableHero) return child;
    return Hero(
      tag: widget.heroTag,
      transitionOnUserGestures: true,
      createRectTween: (begin, end) => MaterialRectArcTween(begin: begin, end: end),
      flightShuttleBuilder: (
        flightContext,
        animation,
        flightDirection,
        fromHeroContext,
        toHeroContext,
      ) {
        final fromIsBust =
            fromHeroContext.findAncestorWidgetOfExactType<AiMascotCompanion>()?.isAppBarMode ??
                isBust;
        final toIsBust =
            toHeroContext.findAncestorWidgetOfExactType<AiMascotCompanion>()?.isAppBarMode ??
                isBust;
        return _MascotHeroShuttle(
          style: style,
          animation: animation,
          flightDirection: flightDirection,
          fromBust: fromIsBust,
          toBust: toIsBust,
        );
      },
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(mascotStyleProvider);
    final scheme = context.colorScheme;
    final brightness = Theme.of(context).brightness;
    final accent = style.accentFor(brightness);

    // Compact AppBar mode (shows live blinking sculpted bust!)
    if (widget.isAppBarMode) {
      final bust = _wrapHero(
        MascotOrb3D(
          style: style,
          size: widget.size,
          interactiveTilt: false,
          showShadow: false,
          showOrbitRing: false,
          bustOnly: true,
          burstTrigger: _burstCount,
        ),
        style,
        isBust: true,
      );
      return GestureDetector(
        onLongPress: _openSwitcher,
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _burstCount++);
          widget.onTap?.call();
        },
        child: bust,
      );
    }

    final greeting = style.greetings[_greetingIndex % style.greetings.length];

    final mascotWidget = ValueListenableBuilder<bool>(
      valueListenable: MascotChangeNotifier.instance.isStudioOpen,
      builder: (context, studioOpen, _) {
        return TickerMode(
          enabled: !studioOpen,
          child: AnimatedScale(
            scale: _pressed ? 0.91 : 1.0,
            duration: AppDurations.short3,
            curve: AppDurations.standard,
            child: _wrapHero(
              MascotOrb3D(
                style: style,
                size: widget.size,
                interactiveTilt: true,
                showShadow: true,
                showOrbitRing: false,
                burstTrigger: _burstCount,
              ),
              style,
              isBust: false,
            ),
          ),
        );
      },
    );

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomRight,
      children: [
        if (widget.showSpeechBubble)
          Positioned(
            bottom: widget.size * 1.24,
            right: 0,
            child: IgnorePointer(
              child: SlideTransition(
                position: _bubbleSlide,
                child: FadeTransition(
                  opacity: _bubbleFade,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 168),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLowest,
                      borderRadius: const BorderRadius.only(
                        topLeft: Radius.circular(14),
                        topRight: Radius.circular(14),
                        bottomLeft: Radius.circular(14),
                        bottomRight: Radius.circular(4),
                      ),
                      border: Border.all(color: accent.withValues(alpha: 0.35)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.12),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(style.emoteIcon, size: 13, color: accent),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            greeting,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: context.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Instant tap (zero double-tap delay!), long-press opens companion studio.
        Semantics(
          button: true,
          label: 'Open PetConnect AI assistant. Long press to change companion.',
          child: GestureDetector(
            onLongPress: _openSwitcher,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: () {
              HapticFeedback.lightImpact();
              setState(() => _burstCount++);
              widget.onTap?.call();
            },
            child: mascotWidget,
          ),
        ),
      ],
    );
  }
}
