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

  void notifyStyleChanged(AiMascotStyle style) {
    currentStyle = style;
    notifyListeners();
  }
}

/// Theme-synced Clinical Herbarium bottom sheet for previewing & switching
/// between the 4 interactive 3D AI companions.
Future<void> showAiMascotSwitcherModal(
  BuildContext context, {
  required AiMascotStyle currentStyle,
  required ValueChanged<AiMascotStyle> onSelect,
}) {
  HapticFeedback.mediumImpact();
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) =>
        _MascotSwitcherSheet(initialStyle: currentStyle, onApply: onSelect),
  );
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

            // Header matching PetEmergencyQrModal / Clinical Herbarium sheets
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
                        'Drag the preview to tilt in 3D. Syncs across Home, AI Hub & Chat.',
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

            // Interactive 3D Preview Stage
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
                    draftContainer.withValues(alpha: 0.9),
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
                    size: 112,
                    interactiveTilt: true,
                    showShadow: true,
                    showOrbitRing: true,
                  ),
                  AppSpacing.vGapSm,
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
            AppSpacing.vGapMd,

            // 2×2 Companion Selection Grid
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 2,
              mainAxisSpacing: AppSpacing.sm + 2,
              crossAxisSpacing: AppSpacing.sm + 2,
              childAspectRatio: 0.94,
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
                                  showOrbitRing: isSelected,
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

/// **MascotOrb3D** — renders the high-craft 3D companion artwork inside a
/// curved glass medallion with buttery-smooth perspective motion:
/// - Dual-harmonic floating + subtle breathing scale
/// - Ambient 3D `Matrix4` pitch/yaw sway
/// - Optional live pan/hover 3D tilt parallax that springs smoothly back
/// - Specular lens highlight shifting opposite the tilt angle
/// - Dynamic ground shadow scaling inversely with float elevation
/// - Botanical rotating collar arc + orbiting 4-point AI sparkle star
/// - 3D Y-axis flip + cross-fade morph via [AnimatedSwitcher] on style change
class MascotOrb3D extends StatefulWidget {
  const MascotOrb3D({
    required this.style,
    required this.size,
    this.interactiveTilt = true,
    this.showShadow = true,
    this.showOrbitRing = true,
    this.animateAmbient = true,
    this.burstTrigger = 0,
    super.key,
  });

  final AiMascotStyle style;
  final double size;
  final bool interactiveTilt;
  final bool showShadow;
  final bool showOrbitRing;
  final bool animateAmbient;
  final int burstTrigger;

  @override
  State<MascotOrb3D> createState() => _MascotOrb3DState();
}

class _MascotOrb3DState extends State<MascotOrb3D>
    with TickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  late final AnimationController _orbitCtrl;
  late final AnimationController _tapCtrl;
  late final AnimationController _tiltResetCtrl;

  Offset _dragTilt = Offset.zero;
  Offset _resetFrom = Offset.zero;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 9000),
    );
    _tapCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
    _tiltResetCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 520),
        )..addListener(() {
          final t = Curves.easeOutBack.transform(_tiltResetCtrl.value);
          setState(() {
            _dragTilt = Offset.lerp(_resetFrom, Offset.zero, t) ?? Offset.zero;
          });
        });

    if (widget.animateAmbient) {
      _floatCtrl.repeat();
      _orbitCtrl.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant MascotOrb3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animateAmbient != widget.animateAmbient) {
      if (widget.animateAmbient) {
        _floatCtrl.repeat();
        _orbitCtrl.repeat();
      } else {
        _floatCtrl.stop();
        _orbitCtrl.stop();
      }
    }
    if (oldWidget.burstTrigger != widget.burstTrigger ||
        oldWidget.style != widget.style) {
      _tapCtrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    _orbitCtrl.dispose();
    _tapCtrl.dispose();
    _tiltResetCtrl.dispose();
    super.dispose();
  }

  void _updateTilt(Offset localDelta) {
    if (!widget.interactiveTilt) return;
    _tiltResetCtrl.stop();
    setState(() {
      _dragTilt = Offset(
        (_dragTilt.dx + localDelta.dx * 0.008).clamp(-0.34, 0.34),
        (_dragTilt.dy - localDelta.dy * 0.008).clamp(-0.30, 0.30),
      );
    });
  }

  void _springTiltBack() {
    if (!widget.interactiveTilt) return;
    _resetFrom = _dragTilt;
    _tiltResetCtrl.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final reduced = AppDurations.prefersReducedMotion(context);
    final accent = widget.style.accentFor(brightness);
    final container = widget.style.containerFor(brightness);
    final size = widget.size;
    final outerSize = widget.showOrbitRing ? size * 1.18 : size;

    Widget orb = AnimatedBuilder(
      animation: Listenable.merge([_floatCtrl, _orbitCtrl, _tapCtrl]),
      builder: (context, _) {
        final phase = reduced || !widget.animateAmbient
            ? 0.0
            : _floatCtrl.value * math.pi * 2;
        final orbitPhase = reduced || !widget.animateAmbient
            ? 0.0
            : _orbitCtrl.value * math.pi * 2;

        // Dual-harmonic organic float & subtle scale breath
        final floatY = reduced || !widget.animateAmbient
            ? 0.0
            : math.sin(phase) * (size * 0.055) +
                  math.sin(phase * 2.0) * (size * 0.012);
        final breathe = reduced || !widget.animateAmbient
            ? 1.0
            : 1.0 + math.sin(phase + 0.8) * 0.022;

        // Tap micro-hop & spring squish
        final tapT = _tapCtrl.value;
        final hopY = tapT > 0 && tapT < 1 && !reduced
            ? -math.sin(tapT * math.pi) * (size * 0.14)
            : 0.0;
        final squish = tapT > 0 && tapT < 1 && !reduced
            ? 1.0 + math.sin(tapT * math.pi * 2.0) * 0.065 * (1.0 - tapT)
            : 1.0;

        // Smooth 3D perspective pitch & yaw (ambient sway + interactive drag)
        final ambientYaw = reduced || !widget.animateAmbient
            ? 0.0
            : math.sin(phase) * 0.095;
        final ambientPitch = reduced || !widget.animateAmbient
            ? 0.0
            : math.cos(phase * 0.9) * 0.048;
        final yaw = ambientYaw + _dragTilt.dx;
        final pitch = ambientPitch + _dragTilt.dy;

        // Shadow narrows/softens as mascot lifts higher
        final liftNorm = ((-floatY - hopY) / (size * 0.18)).clamp(-0.5, 1.0);
        final shadowScale = (1.0 - liftNorm * 0.22).clamp(0.68, 1.12);
        final shadowAlpha = (0.24 - liftNorm * 0.08).clamp(0.10, 0.28);

        final matrix = Matrix4.identity()
          ..setEntry(3, 2, 0.0020)
          ..rotateX(pitch)
          ..rotateY(yaw);

        return SizedBox(
          width: outerSize,
          height: outerSize + (widget.showShadow ? size * 0.14 : 0),
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              // Dynamic Ground Shadow
              if (widget.showShadow)
                Positioned(
                  bottom: 0,
                  child: Transform.scale(
                    scaleX: shadowScale,
                    scaleY: 0.9,
                    child: Container(
                      width: size * 0.68,
                      height: math.max(8, size * 0.12),
                      decoration: BoxDecoration(
                        borderRadius: AppRadius.brPill,
                        boxShadow: [
                          BoxShadow(
                            color: accent.withValues(alpha: shadowAlpha),
                            blurRadius: size * 0.18,
                            spreadRadius: 1,
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(
                              alpha: shadowAlpha * 0.55,
                            ),
                            blurRadius: size * 0.12,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

              // Floating 3D Orb + Rotating Botanical Collar Ring + Burst
              Transform.translate(
                offset: Offset(
                  0,
                  floatY + hopY - (widget.showShadow ? size * 0.05 : 0),
                ),
                child: SizedBox(
                  width: outerSize,
                  height: outerSize,
                  child: Stack(
                    alignment: Alignment.center,
                    clipBehavior: Clip.none,
                    children: [
                      if (widget.showOrbitRing || (tapT > 0 && tapT < 1))
                        CustomPaint(
                          size: Size.square(outerSize),
                          painter: _MascotOrbitPainter(
                            orbitPhase: orbitPhase,
                            burstProgress: reduced ? 0.0 : tapT,
                            accent: accent,
                            brass: Theme.of(context).colorScheme.tertiary,
                            showRing: widget.showOrbitRing,
                          ),
                        ),
                      Transform(
                        alignment: Alignment.center,
                        transform: matrix,
                        child: Transform.scale(
                          scale: breathe * squish,
                          child: _buildMedallion(
                            context,
                            size: size,
                            accent: accent,
                            container: container,
                            specularOffset: Alignment(
                              (-0.45 - yaw * 1.4).clamp(-1.0, 1.0),
                              (-0.55 + pitch * 1.4).clamp(-1.0, 1.0),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );

    if (widget.interactiveTilt) {
      orb = GestureDetector(
        onPanUpdate: (d) => _updateTilt(d.delta),
        onPanEnd: (_) => _springTiltBack(),
        onPanCancel: _springTiltBack,
        child: MouseRegion(
          onHover: (e) {
            final half = outerSize / 2;
            final nx = ((e.localPosition.dx - half) / half).clamp(-1.0, 1.0);
            final ny = ((e.localPosition.dy - half) / half).clamp(-1.0, 1.0);
            setState(() {
              _dragTilt = Offset(nx * 0.24, -ny * 0.20);
            });
          },
          onExit: (_) => _springTiltBack(),
          child: orb,
        ),
      );
    }

    return RepaintBoundary(child: orb);
  }

  Widget _buildMedallion(
    BuildContext context, {
    required double size,
    required Color accent,
    required Color container,
    required Alignment specularOffset,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final decodePx = (size * 3).round().clamp(96, 512);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: container,
        border: Border.all(
          color: accent.withValues(alpha: 0.55),
          width: math.max(1.5, size * 0.028),
        ),
        boxShadow: [
          BoxShadow(
            color: accent.withValues(alpha: 0.26),
            blurRadius: size * 0.24,
            offset: Offset(0, size * 0.06),
          ),
          BoxShadow(
            color: scheme.surface.withValues(alpha: 0.9),
            blurRadius: 0,
            spreadRadius: 1.5,
          ),
        ],
      ),
      child: ClipOval(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 3D Y-axis flip + fade morph when switching mascot styles
            AnimatedSwitcher(
              duration: AppDurations.long1,
              switchInCurve: AppDurations.emphasizedDecelerate,
              switchOutCurve: AppDurations.emphasizedAccelerate,
              transitionBuilder: (child, animation) {
                final angle = (1.0 - animation.value) * (math.pi / 2.2);
                return FadeTransition(
                  opacity: animation,
                  child: Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.002)
                      ..rotateY(angle),
                    child: ScaleTransition(
                      scale: Tween<double>(
                        begin: 0.86,
                        end: 1.0,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                );
              },
              child: Image.asset(
                widget.style.assetPath,
                key: ValueKey(widget.style),
                fit: BoxFit.cover,
                cacheWidth: decodePx,
                cacheHeight: decodePx,
                errorBuilder: (_, __, ___) => ColoredBox(
                  color: container,
                  child: Icon(
                    widget.style.emoteIcon,
                    size: size * 0.45,
                    color: accent,
                  ),
                ),
              ),
            ),

            // Dynamic curved glass specular glint shifting with 3D tilt
            IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: specularOffset,
                    radius: 0.88,
                    colors: [
                      Colors.white.withValues(alpha: 0.30),
                      Colors.white.withValues(alpha: 0.04),
                      Colors.black.withValues(alpha: 0.14),
                    ],
                    stops: const [0.0, 0.42, 1.0],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MascotOrbitPainter extends CustomPainter {
  _MascotOrbitPainter({
    required this.orbitPhase,
    required this.burstProgress,
    required this.accent,
    required this.brass,
    required this.showRing,
  });

  final double orbitPhase;
  final double burstProgress;
  final Color accent;
  final Color brass;
  final bool showRing;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide * 0.48;

    if (showRing) {
      final trackPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..color = accent.withValues(alpha: 0.16);
      canvas.drawCircle(center, radius, trackPaint);

      final arcPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = accent.withValues(alpha: 0.65);
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        orbitPhase - math.pi / 2,
        math.pi * 0.65,
        false,
        arcPaint,
      );

      // Orbiting 4-point AI sparkle star matching PetConnect app icon
      final starPos = Offset(
        center.dx + math.cos(orbitPhase - math.pi / 2) * radius,
        center.dy + math.sin(orbitPhase - math.pi / 2) * radius,
      );
      final twinkle = 0.80 + 0.20 * math.sin(orbitPhase * 3.0);
      _drawStar(
        canvas,
        starPos,
        math.max(4.0, size.shortestSide * 0.055) * twinkle,
        brass,
      );
    }

    // Sparkle burst on tap or companion switch
    if (burstProgress > 0.01 && burstProgress < 0.99) {
      final fade = (1.0 - burstProgress).clamp(0.0, 1.0);
      const count = 6;
      for (var i = 0; i < count; i++) {
        final angle = (i / count) * math.pi * 2 + orbitPhase * 0.5;
        final dist = radius * (0.95 + burstProgress * 0.38);
        final pos = Offset(
          center.dx + math.cos(angle) * dist,
          center.dy + math.sin(angle) * dist,
        );
        _drawStar(
          canvas,
          pos,
          math.max(3.0, size.shortestSide * 0.042) * fade,
          (i.isEven ? brass : accent).withValues(alpha: fade),
        );
      }
    }
  }

  void _drawStar(Canvas canvas, Offset c, double r, Color color) {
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
  bool shouldRepaint(covariant _MascotOrbitPainter old) =>
      old.orbitPhase != orbitPhase ||
      old.burstProgress != burstProgress ||
      old.accent != accent ||
      old.showRing != showRing;
}

/// Interactive **AiMascotCompanion** widget powered by [mascotStyleProvider].
///
/// Renders the smooth 3D companion orb, optional theme-aware speech bubble,
/// and an optional visible switcher badge so users can easily discover and
/// change their companion.
class AiMascotCompanion extends ConsumerStatefulWidget {
  const AiMascotCompanion({
    this.size = 76,
    this.showSpeechBubble = true,
    this.showSwitcherBadge = true,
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
  Timer? _periodicTimer;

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

    if (widget.showSpeechBubble && !widget.isAppBarMode) {
      _initialTimer = Timer(const Duration(milliseconds: 1400), () {
        if (mounted) _showGreeting();
      });
      _periodicTimer = Timer.periodic(const Duration(seconds: 12), (_) {
        if (mounted) _showGreeting();
      });
    }
  }

  @override
  void dispose() {
    _initialTimer?.cancel();
    _hideTimer?.cancel();
    _periodicTimer?.cancel();
    _bubbleCtrl.dispose();
    super.dispose();
  }

  void _showGreeting() {
    final style = ref.read(mascotStyleProvider);
    setState(() {
      _greetingIndex = (_greetingIndex + 1) % style.greetings.length;
      _burstCount++;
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

  @override
  Widget build(BuildContext context) {
    final style = ref.watch(mascotStyleProvider);
    final scheme = context.colorScheme;
    final brightness = Theme.of(context).brightness;
    final accent = style.accentFor(brightness);

    // Compact AppBar mode
    if (widget.isAppBarMode) {
      final orb = MascotOrb3D(
        style: style,
        size: widget.size,
        interactiveTilt: false,
        showShadow: false,
        showOrbitRing: false,
        burstTrigger: _burstCount,
      );
      return GestureDetector(
        onTap: () {
          HapticFeedback.lightImpact();
          setState(() => _burstCount++);
          widget.onTap?.call();
        },
        child: widget.enableHero ? Hero(tag: widget.heroTag, child: orb) : orb,
      );
    }

    final greeting = style.greetings[_greetingIndex % style.greetings.length];

    Widget orbWidget = AnimatedScale(
      scale: _pressed ? 0.91 : 1.0,
      duration: AppDurations.short3,
      curve: AppDurations.standard,
      child: MascotOrb3D(
        style: style,
        size: widget.size,
        interactiveTilt: true,
        showShadow: true,
        showOrbitRing: true,
        burstTrigger: _burstCount,
      ),
    );

    if (widget.enableHero) {
      orbWidget = Hero(
        tag: widget.heroTag,
        flightShuttleBuilder: (_, animation, __, fromCtx, ___) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: AppDurations.standard,
          );
          return ScaleTransition(
            scale: Tween<double>(begin: 1.0, end: 0.88).animate(curved),
            child: fromCtx.widget,
          );
        },
        child: orbWidget,
      );
    }

    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomRight,
      children: [
        // Floating theme-aware speech bubble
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
                          color: Colors.black.withValues(alpha: 0.10),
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

        // Interactive 3D Companion Orb
        GestureDetector(
          onLongPress: _openSwitcher,
          onDoubleTap: _openSwitcher,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => _burstCount++);
            if (widget.showSpeechBubble) _showGreeting();
            widget.onTap?.call();
          },
          child: orbWidget,
        ),

        // Discoverable compact switcher badge
        if (widget.showSwitcherBadge)
          Positioned(
            bottom: 2,
            left: -2,
            child: Tooltip(
              message: 'Change 3D companion',
              child: Material(
                color: scheme.surfaceContainerLowest,
                elevation: 2,
                shape: CircleBorder(
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.65),
                  ),
                ),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: _openSwitcher,
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: Icon(
                      Icons.swap_horiz_rounded,
                      size: 14,
                      color: accent,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
