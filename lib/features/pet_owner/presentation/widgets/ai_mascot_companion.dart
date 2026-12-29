import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/mascot_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_bottom_nav_bar.dart';

/// Available 3D AI Mascot Companion styles (100% procedural ceramic-3D).
enum AiMascotStyle {
  classic, // Aero (3D Companion Bot)
  cat, // Neko (3D Cat Bot)
  dog, // Pup (3D Dog Bot)
  astral, // Astral (3D Space Chibi)
}

/// Interactive emotes playable inside the studio preview (and on tap/triggers).
enum MascotEmote { idle, wave, spin360, celebrate, peek }

extension MascotEmoteExt on MascotEmote {
  String get label => switch (this) {
    MascotEmote.idle => 'Idle',
    MascotEmote.wave => 'Wave',
    MascotEmote.spin360 => '360°',
    MascotEmote.celebrate => 'Celebrate',
    MascotEmote.peek => 'Peek',
  };

  IconData get icon => switch (this) {
    MascotEmote.idle => Icons.auto_awesome_rounded,
    MascotEmote.wave => Icons.waving_hand_rounded,
    MascotEmote.spin360 => Icons.threesixty_rounded,
    MascotEmote.celebrate => Icons.celebration_rounded,
    MascotEmote.peek => Icons.mood_rounded,
  };

  Duration get duration => switch (this) {
    MascotEmote.idle => Duration.zero,
    MascotEmote.wave => const Duration(milliseconds: 1150),
    MascotEmote.spin360 => const Duration(milliseconds: 1450),
    MascotEmote.celebrate => const Duration(milliseconds: 1350),
    MascotEmote.peek => const Duration(milliseconds: 1250),
  };
}

/// Picks the next autonomous reaction weighted by [tab] while guaranteeing no
/// back-to-back repeat of [previous].
MascotEmote pickAutonomousMascotEmote({
  OwnerTab? tab,
  required MascotEmote previous,
  required math.Random random,
}) {
  final weights = switch (tab) {
    OwnerTab.community => const <MascotEmote, int>{
      MascotEmote.wave: 40,
      MascotEmote.peek: 35,
      MascotEmote.celebrate: 15,
      MascotEmote.spin360: 10,
    },
    OwnerTab.collar => const <MascotEmote, int>{
      MascotEmote.spin360: 35,
      MascotEmote.peek: 30,
      MascotEmote.wave: 25,
      MascotEmote.celebrate: 10,
    },
    OwnerTab.profile => const <MascotEmote, int>{
      MascotEmote.celebrate: 30,
      MascotEmote.wave: 30,
      MascotEmote.peek: 25,
      MascotEmote.spin360: 15,
    },
    OwnerTab.home || OwnerTab.pets || null => const <MascotEmote, int>{
      MascotEmote.wave: 35,
      MascotEmote.peek: 25,
      MascotEmote.spin360: 20,
      MascotEmote.celebrate: 20,
    },
  };

  final candidates = weights.entries
      .where((e) => e.key != previous)
      .toList(growable: false);
  final total = candidates.fold<int>(0, (sum, e) => sum + e.value);
  var roll = random.nextInt(total);
  for (final entry in candidates) {
    roll -= entry.value;
    if (roll < 0) return entry.key;
  }
  return candidates.first.key;
}

extension AiMascotStyleExt on AiMascotStyle {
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

  String get shortRole => switch (this) {
    AiMascotStyle.classic => 'Calm wellness guide',
    AiMascotStyle.cat => 'Gentle feline guide',
    AiMascotStyle.dog => 'Playful routine guide',
    AiMascotStyle.astral => 'Curious deep helper',
  };

  String get roleTag => switch (this) {
    AiMascotStyle.classic => 'CLASSIC 3D',
    AiMascotStyle.cat => 'FELINE 3D',
    AiMascotStyle.dog => 'CANINE 3D',
    AiMascotStyle.astral => 'COSMIC 3D',
  };

  String get tagline => shortRole;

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

/// Lightweight studio-open coordinator pausing background FAB tickers while
/// the Companion Studio bottom sheet is visible.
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

/// Single-page Clinical Herbarium bottom sheet for previewing, spinning 360°,
/// testing 4 emotes, and switching between the 4 live procedural 3D companions
/// with **zero vertical scrolling** on compact phones (`360×780`) and tablets.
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
  MascotEmote _emote = MascotEmote.idle;
  int _emoteTrigger = 0;
  int _resetAngleTrigger = 0;

  static const _studioEmotes = <MascotEmote>[
    MascotEmote.wave,
    MascotEmote.spin360,
    MascotEmote.celebrate,
    MascotEmote.peek,
  ];

  void _triggerEmote(MascotEmote emote) {
    HapticFeedback.lightImpact();
    setState(() {
      _emote = emote;
      _emoteTrigger++;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final brightness = Theme.of(context).brightness;
    final draftAccent = _draftStyle.accentFor(brightness);
    final draftContainer = _draftStyle.containerFor(brightness);
    final screenH = MediaQuery.sizeOf(context).height;
    final previewSize = screenH < 700 ? 84.0 : 102.0;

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
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.md + 2,
        10,
        AppSpacing.md + 2,
        context.viewPadding.bottom + 14,
      ),
      // Single-page layout fits ~560–595px without scrolling on 360×780+;
      // SingleChildScrollView stays only as a landscape/accessibility fallback.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                  borderRadius: AppRadius.brPill,
                ),
              ),
            ),
            const SizedBox(height: 10),

            // Compact Header
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'AI COMPANION STUDIO',
                        style: AppTypography.mono(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.1,
                          color: draftAccent,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Choose your 3D guide',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.titleLarge?.copyWith(
                          color: scheme.onSurface,
                          fontWeight: AppTypography.semiBold,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.close_rounded, size: 19),
                  tooltip: 'Close',
                  constraints: const BoxConstraints(
                    minWidth: 38,
                    minHeight: 38,
                  ),
                  style: IconButton.styleFrom(
                    backgroundColor: scheme.surfaceContainerHigh,
                    foregroundColor: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Live 360° Hand-Draggable Preview Stage
            AnimatedContainer(
              duration: AppDurations.medium2,
              curve: AppDurations.standard,
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                gradient: RadialGradient(
                  center: const Alignment(0, -0.25),
                  radius: 1.0,
                  colors: [
                    draftContainer.withValues(alpha: 0.90),
                    scheme.surfaceContainerLow,
                  ],
                ),
                borderRadius: AppRadius.brSection,
                border: Border.all(color: draftAccent.withValues(alpha: 0.28)),
              ),
              child: Stack(
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surface.withValues(alpha: 0.72),
                        borderRadius: AppRadius.brPill,
                        border: Border.all(
                          color: scheme.outlineVariant.withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.threesixty_rounded,
                            size: 13,
                            color: draftAccent,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Drag to spin',
                            style: AppTypography.mono(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: -4,
                    right: -4,
                    child: IconButton(
                      tooltip: 'Reset angle',
                      icon: Icon(
                        Icons.restart_alt_rounded,
                        size: 18,
                        color: scheme.onSurfaceVariant,
                      ),
                      onPressed: () {
                        HapticFeedback.selectionClick();
                        setState(() => _resetAngleTrigger++);
                      },
                    ),
                  ),
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MascotOrb3D(
                          style: _draftStyle,
                          size: previewSize,
                          interactiveTilt: true,
                          allowSpin360: true,
                          showShadow: true,
                          showOrbitRing: false,
                          emote: _emote,
                          emoteTrigger: _emoteTrigger,
                          resetAngleTrigger: _resetAngleTrigger,
                        ),
                        const SizedBox(height: 2),
                        AnimatedSwitcher(
                          duration: AppDurations.short4,
                          switchInCurve: AppDurations.standard,
                          child: Column(
                            key: ValueKey(_draftStyle),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _draftStyle.displayName,
                                style: context.textTheme.titleSmall?.copyWith(
                                  fontWeight: AppTypography.bold,
                                  color: scheme.onSurface,
                                ),
                              ),
                              Text(
                                '"${_draftStyle.greetings.first}"',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: draftAccent,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // 4 Interactive Emote Buttons
            Row(
              children: _studioEmotes.map((emote) {
                final isLast = emote == _studioEmotes.last;
                final isActive = _emote == emote;
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.only(right: isLast ? 0 : 6),
                    child: Material(
                      color: isActive
                          ? draftContainer
                          : scheme.surfaceContainerLowest,
                      shape: RoundedRectangleBorder(
                        borderRadius: AppRadius.brPill,
                        side: BorderSide(
                          color: isActive
                              ? draftAccent.withValues(alpha: 0.7)
                              : scheme.outlineVariant.withValues(alpha: 0.5),
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _triggerEmote(emote),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 8,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                emote.icon,
                                size: 14,
                                color: isActive
                                    ? draftAccent
                                    : scheme.onSurfaceVariant,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  emote.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: context.textTheme.labelSmall?.copyWith(
                                    fontSize: 10.5,
                                    fontWeight: isActive
                                        ? AppTypography.bold
                                        : AppTypography.semiBold,
                                    color: isActive
                                        ? draftAccent
                                        : scheme.onSurface,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),

            // Fixed-height 2×2 Companion Selection Grid (fits one screen on
            // both 360×780 phones and tablets with zero wasted vertical space)
            GridView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                mainAxisExtent: 82,
              ),
              children: AiMascotStyle.values.map((style) {
                final isSelected = _draftStyle == style;
                final accent = style.accentFor(brightness);
                final container = style.containerFor(brightness);

                return Material(
                  color: isSelected
                      ? container.withValues(alpha: 0.72)
                      : scheme.surfaceContainerLowest,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppRadius.brLg,
                    side: BorderSide(
                      color: isSelected
                          ? accent
                          : scheme.outlineVariant.withValues(alpha: 0.48),
                      width: isSelected ? 1.8 : 1.0,
                    ),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () {
                      HapticFeedback.selectionClick();
                      setState(() {
                        _draftStyle = style;
                        _emote = MascotEmote.wave;
                        _emoteTrigger++;
                      });
                    },
                    child: Stack(
                      children: [
                        if (isSelected)
                          Positioned(
                            top: 7,
                            right: 7,
                            child: Container(
                              width: 18,
                              height: 18,
                              decoration: BoxDecoration(
                                color: accent,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.check_rounded,
                                size: 12,
                                color: brightness == Brightness.dark
                                    ? scheme.surface
                                    : Colors.white,
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          child: Row(
                            children: [
                              MascotOrb3D(
                                style: style,
                                size: 46,
                                interactiveTilt: false,
                                showShadow: false,
                                showOrbitRing: false,
                                animateAmbient: false,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      style.shortName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.textTheme.labelLarge
                                          ?.copyWith(
                                            fontWeight: isSelected
                                                ? AppTypography.bold
                                                : AppTypography.semiBold,
                                            color: scheme.onSurface,
                                          ),
                                    ),
                                    const SizedBox(height: 1),
                                    Text(
                                      style.shortRole,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: context.textTheme.labelSmall
                                          ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                            fontSize: 10,
                                            height: 1.15,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 14),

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
                minimumSize: const Size.fromHeight(46),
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

/// Static miniature sculpted 3D mascot head badge for chat message rows,
/// watching [mascotStyleProvider] directly (zero stale sync hazard, zero ticker).
class SculptedMascotAvatar extends ConsumerWidget {
  const SculptedMascotAvatar({this.style, this.size = 24, super.key});

  final AiMascotStyle? style;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final AiMascotStyle effectiveStyle;
    if (style != null) {
      effectiveStyle = style!;
    } else {
      effectiveStyle = ref.watch(mascotStyleProvider);
    }
    final brightness = Theme.of(context).brightness;
    final brass = Theme.of(context).colorScheme.tertiary;
    final accent = effectiveStyle.accentFor(brightness);
    final container = effectiveStyle.containerFor(brightness);
    final glow = effectiveStyle.visorGlowFor(brightness);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: container,
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.0),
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
          yaw: 0.0,
          pitch: 0.0,
          expression: _MascotExpression.happy,
          activeEmote: MascotEmote.idle,
          emoteProgress: 0.0,
          burstProgress: 0.0,
          showShadow: false,
          showHaloAura: false,
          bustOnly: true,
        ),
      ),
    );
  }
}

enum _MascotExpression { happy, sparkle, love, attentive, shy, celebrate }

/// Holds mutable high-frequency drag/inertia pose so `CustomPaint` repaints
/// directly without calling `setState()` every frame.
class _MascotPoseNotifier extends ChangeNotifier {
  double yaw = 0.0; // Unbounded radians for true 360° turntable rotation
  double pitch = 0.0; // Clamped [-0.30, 0.30]
  bool isHovered = false;

  void update({double? nextYaw, double? nextPitch, bool? hovered}) {
    var changed = false;
    if (nextYaw != null && nextYaw != yaw) {
      yaw = nextYaw;
      changed = true;
    }
    if (nextPitch != null && nextPitch != pitch) {
      pitch = nextPitch;
      changed = true;
    }
    if (hovered != null && hovered != isHovered) {
      isHovered = hovered;
      changed = true;
    }
    if (changed) notifyListeners();
  }
}

/// **MascotOrb3D** — renders a live, freestanding, zero-blur ceramic-3D
/// sculpted companion with true cylindrical/spherical 360° yaw projection,
/// genuine back-view geometry, hand-drag inertia spin, and 4 expressive emotes:
/// `wave`, `spin360`, `celebrate`, and `peek`.
class MascotOrb3D extends StatefulWidget {
  const MascotOrb3D({
    required this.style,
    required this.size,
    this.interactiveTilt = true,
    this.allowSpin360 = false,
    this.showShadow = true,
    this.showOrbitRing = false,
    this.animateAmbient = true,
    this.bustOnly = false,
    this.burstTrigger = 0,
    this.emote = MascotEmote.idle,
    this.emoteTrigger = 0,
    this.resetAngleTrigger = 0,
    this.autonomousEmotes = false,
    this.autonomousEmoteTab,
    this.onEmotePlayed,
    super.key,
  });

  final AiMascotStyle style;
  final double size;
  final bool interactiveTilt;

  /// When true (used in AI Companion Studio), horizontal drag rotates freely
  /// through 360° with velocity inertia and stays at the angle you release.
  final bool allowSpin360;
  final bool showShadow;
  final bool showOrbitRing;
  final bool animateAmbient;
  final bool bustOnly;
  final int burstTrigger;
  final MascotEmote emote;
  final int emoteTrigger;
  final int resetAngleTrigger;

  /// Opt-in ambient reactions (wave, peek, spin360, celebrate) scheduled via a
  /// jittered one-shot timer with zero widget rebuilds and 6 strict pause gates.
  final bool autonomousEmotes;
  final OwnerTab? autonomousEmoteTab;

  /// Optional observer invoked when an emote starts (used by tests/telemetry).
  final ValueChanged<MascotEmote>? onEmotePlayed;

  @override
  State<MascotOrb3D> createState() => _MascotOrb3DState();
}

class _MascotOrb3DState extends State<MascotOrb3D>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _ambientCtrl;
  late final AnimationController _emoteCtrl;
  late final AnimationController _inertiaCtrl;
  late final _MascotPoseNotifier _pose;

  MascotEmote _activeEmote = MascotEmote.idle;
  MascotEmote _lastAutoEmote = MascotEmote.idle;
  Timer? _autoEmoteTimer;
  final math.Random _rng = math.Random();
  bool _hasPlayedInitialWave = false;
  bool _appResumed = true;
  bool _tickerEnabled = true;
  bool _routeIsCurrent = true;
  double _resetFromYaw = 0.0;
  double _resetFromPitch = 0.0;
  bool _isResetting = false;
  bool _reducedMotion = false;
  bool _isDragging = false;
  int _tapTick = 0;

  // Master ambient cycle lengths (single clock drives everything smoothly!).
  static const _cycleMs = 15600; // Clean harmonic LCM-like cycle
  static const _initialWaveDelay = Duration(seconds: 4);
  static const _minAutoIntervalMs = 10000;
  static const _autoIntervalJitterMs = 8001; // 10s–18s inclusive

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _appResumed = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    MascotChangeNotifier.instance.isStudioOpen.addListener(
      _onStudioOpenChanged,
    );

    _pose = _MascotPoseNotifier();
    _ambientCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _cycleMs),
    );
    _emoteCtrl =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1150),
        )..addStatusListener((status) {
          if (status == AnimationStatus.completed) {
            _activeEmote = MascotEmote.idle;
          }
        });
    _inertiaCtrl = AnimationController.unbounded(vsync: this)
      ..addListener(_onInertiaTick);

    if (widget.animateAmbient) {
      _ambientCtrl.repeat();
    }
  }

  void _onStudioOpenChanged() {
    if (!mounted) return;
    _syncAutonomousTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appResumed = state == AppLifecycleState.resumed;
    _syncAutonomousTimer();
  }

  bool get _canScheduleAutonomous {
    return widget.autonomousEmotes &&
        _tickerEnabled &&
        !MascotChangeNotifier.instance.isStudioOpen.value &&
        !_reducedMotion &&
        _appResumed &&
        _routeIsCurrent;
  }

  void _cancelAutonomousTimer() {
    _autoEmoteTimer?.cancel();
    _autoEmoteTimer = null;
  }

  void _syncAutonomousTimer() {
    if (!_canScheduleAutonomous) {
      _cancelAutonomousTimer();
      return;
    }
    if (_autoEmoteTimer != null) return;
    final delay = !_hasPlayedInitialWave
        ? _initialWaveDelay
        : Duration(
            milliseconds:
                _minAutoIntervalMs + _rng.nextInt(_autoIntervalJitterMs),
          );
    _autoEmoteTimer = Timer(delay, _onAutonomousTick);
  }

  void _onAutonomousTick() {
    _autoEmoteTimer = null;
    if (!mounted || !_canScheduleAutonomous) return;

    // Gate 6: never interrupt an active drag or running emote.
    if (_isDragging || _emoteCtrl.isAnimating) {
      _syncAutonomousTimer();
      return;
    }

    final MascotEmote next;
    if (!_hasPlayedInitialWave) {
      _hasPlayedInitialWave = true;
      next = MascotEmote.wave;
    } else {
      next = pickAutonomousMascotEmote(
        tab: widget.autonomousEmoteTab,
        previous: _lastAutoEmote,
        random: _rng,
      );
    }
    _lastAutoEmote = next;
    _playEmote(next);
    _syncAutonomousTimer();
  }

  void _onInertiaTick() {
    if (_isResetting) {
      final t = Curves.easeOutBack.transform(
        _inertiaCtrl.value.clamp(0.0, 1.0),
      );
      _pose.update(
        nextYaw: _resetFromYaw * (1.0 - t),
        nextPitch: _resetFromPitch * (1.0 - t),
      );
      if (_inertiaCtrl.value >= 1.0) _isResetting = false;
    } else {
      _pose.update(nextYaw: _inertiaCtrl.value);
    }
  }

  void _syncAmbientLoops() {
    final shouldRun = widget.animateAmbient && !_reducedMotion;
    if (shouldRun) {
      if (!_ambientCtrl.isAnimating) _ambientCtrl.repeat();
    } else {
      _ambientCtrl.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = AppDurations.prefersReducedMotion(context);
    _tickerEnabled = TickerMode.valuesOf(context).enabled;
    _routeIsCurrent = ModalRoute.of(context)?.isCurrent ?? true;
    _syncAmbientLoops();
    _syncAutonomousTimer();
  }

  @override
  void didUpdateWidget(covariant MascotOrb3D oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animateAmbient != widget.animateAmbient) {
      _syncAmbientLoops();
    }
    if (oldWidget.autonomousEmotes != widget.autonomousEmotes) {
      _syncAutonomousTimer();
    }
    if (oldWidget.resetAngleTrigger != widget.resetAngleTrigger) {
      _animateAngleReset();
    }
    if (oldWidget.emoteTrigger != widget.emoteTrigger &&
        widget.emote != MascotEmote.idle) {
      _playEmote(widget.emote);
    } else if (oldWidget.burstTrigger != widget.burstTrigger ||
        oldWidget.style != widget.style) {
      _tapTick++;
      _playEmote(_tapTick.isEven ? MascotEmote.celebrate : MascotEmote.wave);
    }
  }

  void _playEmote(MascotEmote emote) {
    if (_reducedMotion) {
      _activeEmote = MascotEmote.idle;
      return;
    }
    _inertiaCtrl.stop();
    _isResetting = false;
    if (emote == MascotEmote.spin360) {
      // Align gracefully before spinning a full crisp 360°.
      _pose.update(nextPitch: 0.0);
    }
    _activeEmote = emote;
    widget.onEmotePlayed?.call(emote);
    _emoteCtrl.duration = emote.duration;
    _emoteCtrl.forward(from: 0.0);
  }

  void _animateAngleReset() {
    _inertiaCtrl.stop();
    final shortestYaw = math.atan2(math.sin(_pose.yaw), math.cos(_pose.yaw));
    _resetFromYaw = shortestYaw;
    _resetFromPitch = _pose.pitch;
    _isResetting = true;
    _inertiaCtrl.value = 0.0;
    if (_reducedMotion) {
      _pose.update(nextYaw: 0.0, nextPitch: 0.0);
      _isResetting = false;
      return;
    }
    _inertiaCtrl.animateTo(
      1.0,
      duration: const Duration(milliseconds: 520),
      curve: Curves.linear,
    );
  }

  void _onPanStart(DragStartDetails details) {
    if (!widget.interactiveTilt) return;
    _isDragging = true;
    _isResetting = false;
    _inertiaCtrl.stop();
  }

  void _onPanUpdate(DragUpdateDetails details) {
    if (!widget.interactiveTilt) return;
    if (widget.allowSpin360) {
      // Hand-drag turntable: dragging right turns the front rightward!
      _pose.update(
        nextYaw: _pose.yaw + details.delta.dx * 0.022,
        nextPitch: (_pose.pitch - details.delta.dy * 0.006).clamp(-0.30, 0.30),
      );
    } else {
      _pose.update(
        nextYaw: (_pose.yaw + details.delta.dx * 0.010).clamp(-0.55, 0.55),
        nextPitch: (_pose.pitch - details.delta.dy * 0.008).clamp(-0.28, 0.28),
      );
    }
  }

  void _onPanEnd(DragEndDetails details) {
    if (!widget.interactiveTilt) return;
    _isDragging = false;
    if (widget.allowSpin360 && !_reducedMotion) {
      final vx = details.velocity.pixelsPerSecond.dx * 0.016;
      if (vx.abs() > 0.35) {
        final sim = FrictionSimulation(0.14, _pose.yaw, vx.clamp(-14.0, 14.0));
        _isResetting = false;
        _inertiaCtrl.animateWith(sim);
      }
    } else if (!widget.allowSpin360) {
      _animateAngleReset();
    }
  }

  @override
  void dispose() {
    _cancelAutonomousTimer();
    MascotChangeNotifier.instance.isStudioOpen.removeListener(
      _onStudioOpenChanged,
    );
    WidgetsBinding.instance.removeObserver(this);
    _ambientCtrl.dispose();
    _emoteCtrl.dispose();
    _inertiaCtrl.dispose();
    _pose.dispose();
    super.dispose();
  }

  /// Smooth asymmetric double-blink envelope (0 = open, 1 = closed).
  double _computeBlink(double phaseSec) {
    final t = (phaseSec % 4.2) / 4.2;
    if (t > 0.08 && t < 0.145) {
      return math.sin(((t - 0.08) / 0.065) * math.pi);
    }
    if (t > 0.62 && t < 0.675) {
      return math.sin(((t - 0.62) / 0.055) * math.pi);
    }
    if (t > 0.705 && t < 0.755) {
      return math.sin(((t - 0.705) / 0.050) * math.pi);
    }
    return 0.0;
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

    final repaintListenable = Listenable.merge([
      _ambientCtrl,
      _emoteCtrl,
      _pose,
    ]);

    // AnimatedSwitcher lives OUTSIDE per-frame repaint so ticks never rebuild it!
    Widget painted = AnimatedSwitcher(
      duration: reduced ? Duration.zero : AppDurations.medium2,
      switchInCurve: AppDurations.emphasizedDecelerate,
      switchOutCurve: AppDurations.emphasizedAccelerate,
      child: SizedBox(
        key: ValueKey(widget.style),
        width: canvasW,
        height: canvasH,
        child: AnimatedBuilder(
          animation: repaintListenable,
          builder: (context, _) {
            final active = !reduced && widget.animateAmbient;
            final tSec = active
                ? _ambientCtrl.value * (_cycleMs / 1000.0)
                : 0.0;
            final floatPhase = tSec * (math.pi * 2 / 3.9);
            final wavePhase = tSec * (math.pi * 2 / 2.6);
            final orbitPhase = active ? tSec * (math.pi * 2 / 7.8) : 0.4;
            final blink = active ? _computeBlink(tSec) : 0.0;

            final emote = (!reduced && _emoteCtrl.isAnimating)
                ? _activeEmote
                : MascotEmote.idle;
            final ep = emote == MascotEmote.idle ? 0.0 : _emoteCtrl.value;

            // Compose ambient sway + user 360° drag + emote spin/peek!
            double extraYaw = 0.0;
            if (emote == MascotEmote.spin360) {
              extraYaw = Curves.easeInOutCubic.transform(ep) * math.pi * 2;
            } else if (emote == MascotEmote.peek) {
              extraYaw = math.sin(ep * math.pi) * 0.46;
            } else if (active && !_isDragging && !_inertiaCtrl.isAnimating) {
              extraYaw =
                  math.sin(floatPhase * 0.65) *
                  (widget.allowSpin360 ? 0.06 : 0.14);
            }

            final effectiveYaw = _pose.yaw + extraYaw;
            final effectivePitch =
                _pose.pitch +
                (active ? math.cos(floatPhase * 0.9) * 0.04 : 0.0);

            // Resolve facial expression from emote / hover / drag.
            final expression = switch (emote) {
              MascotEmote.celebrate => _MascotExpression.celebrate,
              MascotEmote.wave => _MascotExpression.sparkle,
              MascotEmote.peek => _MascotExpression.shy,
              MascotEmote.spin360 =>
                ep > 0.72 ? _MascotExpression.love : _MascotExpression.happy,
              MascotEmote.idle =>
                (_pose.isHovered || _isDragging)
                    ? _MascotExpression.attentive
                    : _MascotExpression.happy,
            };

            return CustomPaint(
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
                blinkFactor: blink,
                yaw: effectiveYaw,
                pitch: effectivePitch,
                expression: expression,
                activeEmote: emote,
                emoteProgress: ep,
                burstProgress:
                    (emote == MascotEmote.celebrate ||
                        emote == MascotEmote.wave)
                    ? ep
                    : 0.0,
                showShadow: widget.showShadow && !widget.bustOnly,
                showHaloAura: widget.showOrbitRing && !widget.bustOnly,
                bustOnly: widget.bustOnly,
              ),
            );
          },
        ),
      ),
    );

    if (widget.interactiveTilt) {
      painted = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanStart: _onPanStart,
        onPanUpdate: _onPanUpdate,
        onPanEnd: _onPanEnd,
        onPanCancel: () => _isDragging = false,
        onDoubleTap: widget.allowSpin360 ? _animateAngleReset : null,
        child: MouseRegion(
          onEnter: (_) => _pose.update(hovered: true),
          onExit: (_) => _pose.update(hovered: false),
          child: painted,
        ),
      );
    }

    return RepaintBoundary(child: painted);
  }
}

/// Zero-blur ceramic-3D sculpted companion painter with true cylindrical
/// 360° yaw projection, depth-sorted limbs/ears/tails/halo, genuine back-view
/// geometry, and 4 expressive emotes (`wave`, `spin360`, `celebrate`, `peek`).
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
    required this.yaw,
    required this.pitch,
    required this.expression,
    required this.activeEmote,
    required this.emoteProgress,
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
  final double yaw;
  final double pitch;
  final _MascotExpression expression;
  final MascotEmote activeEmote;
  final double emoteProgress;
  final double burstProgress;
  final bool showShadow;
  final bool showHaloAura;
  final bool bustOnly;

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

    final cosY = math.cos(yaw);
    final sinY = math.sin(yaw);
    final isBack = cosY < 0;

    if (bustOnly) {
      _paintBustOnly(canvas, w, h, cx, sinY, cosY, isBack);
      return;
    }

    // Emote-driven vertical hop, squash/stretch, head nod/tilt, & arm motion!
    double hopY = 0.0;
    double squashX = 1.0;
    double squashY = 1.0;
    double emoteHeadTilt = 0.0;
    double celebrateArmLift = 0.0;
    double peekTuck = 0.0;
    double waveBoost = 0.0;

    switch (activeEmote) {
      case MascotEmote.celebrate:
        // Joyful double-bounce hop!
        final bounce = math.sin(emoteProgress * math.pi * 2).abs();
        hopY = -bounce * (h * 0.125);
        final sq =
            math.cos(emoteProgress * math.pi * 4) * 0.06 * (1 - emoteProgress);
        squashX = 1.0 + sq;
        squashY = 1.0 - sq;
        celebrateArmLift = math.sin(emoteProgress * math.pi);
        emoteHeadTilt = math.sin(emoteProgress * math.pi * 4) * 0.09;
      case MascotEmote.wave:
        waveBoost = math.sin(emoteProgress * math.pi) * 0.55;
        emoteHeadTilt = math.sin(emoteProgress * math.pi) * 0.11;
      case MascotEmote.spin360:
        final finishHop = emoteProgress > 0.65
            ? math.sin(((emoteProgress - 0.65) / 0.35) * math.pi)
            : 0.0;
        hopY = -finishHop * (h * 0.075);
        celebrateArmLift = finishHop * 0.55;
      case MascotEmote.peek:
        peekTuck = math.sin(emoteProgress * math.pi);
        hopY = peekTuck * (h * 0.025);
        emoteHeadTilt = -peekTuck * 0.16;
      case MascotEmote.idle:
        break;
    }

    // Dual-harmonic organic float + overlapping follow-through lag
    final bodyBob =
        math.sin(floatPhase) * (h * 0.032) +
        math.sin(floatPhase * 2.0) * (h * 0.007) +
        hopY;
    final headBob =
        math.sin(floatPhase - 0.36) * (h * 0.038) +
        math.sin((floatPhase - 0.36) * 2.0) * (h * 0.007) +
        hopY +
        peekTuck * h * 0.02;
    final earLag = math.sin(floatPhase - 0.72) + celebrateArmLift * 0.7;
    final breathe = 1.0 + math.sin(floatPhase + 0.6) * 0.022;
    final headTilt =
        math.sin(floatPhase - 0.25) * 0.055 + sinY * 0.05 + emoteHeadTilt;

    // 1. Optional ambient halo aura (always false by default per design)
    if (showHaloAura) {
      _paintAmbientAura(canvas, Offset(cx, h * 0.48 + bodyBob * 0.4), w * 0.42);
    }

    // 2. Dual-layer soft grounded shadow (zero blur filter cost!)
    if (showShadow) {
      final lift = (-bodyBob / (h * 0.08)).clamp(-1.0, 1.0);
      final shScale = (1.0 - lift * 0.25).clamp(0.65, 1.15);
      final shAlpha = ((isDark ? 0.42 : 0.22) - lift * 0.06).clamp(0.08, 0.48);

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
              Colors.black.withValues(alpha: shAlpha * 0.55),
              accent.withValues(alpha: shAlpha * 0.20),
              Colors.transparent,
            ],
            stops: const [0.0, 0.50, 1.0],
          ).createShader(wideRect),
      );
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
              Colors.black.withValues(alpha: shAlpha),
              Colors.transparent,
            ],
          ).createShader(coreRect),
      );
    }

    canvas.save();
    canvas.translate(cx, h * 0.72 + bodyBob);
    canvas.scale(squashX, squashY);
    canvas.translate(-cx, -(h * 0.72 + bodyBob));

    // Depth-sorted arm anchors projected onto torso cylinder
    final shoulderR = w * 0.225;
    final leftArmX = cx - cosY * shoulderR;
    final leftArmZ = sinY; // > 0 means closer to viewer
    final rightArmX = cx + cosY * shoulderR;
    final rightArmZ = -sinY;

    final leftSway = math.sin(floatPhase - 0.5) * 0.14;
    final leftAngle =
        0.42 + leftSway - celebrateArmLift * 2.55 - peekTuck * 0.95;

    final wavePrimary = math.sin(
      wavePhase + (waveBoost > 0 ? emoteProgress * math.pi * 4 : 0),
    );
    final waveDouble = math.sin(wavePhase * 2.0 + 0.4);
    final rightAngle =
        -1.08 +
        wavePrimary * (0.34 + waveBoost * 0.35) +
        waveDouble * 0.08 -
        celebrateArmLift * 1.45 +
        peekTuck * 0.45;

    void drawTail() {
      if (style == AiMascotStyle.cat) {
        _paintCatTail(
          canvas,
          Offset(cx - sinY * w * 0.12, h * 0.74 + bodyBob),
          w,
          h,
          sinY,
          cosY,
        );
      } else if (style == AiMascotStyle.dog) {
        _paintDogTail(
          canvas,
          Offset(cx - sinY * w * 0.12, h * 0.74 + bodyBob),
          w,
          h,
          sinY,
          cosY,
        );
      }
    }

    // Back tails render behind torso when facing forward
    if (!isBack) drawTail();

    // Far-side arm behind torso
    if (leftArmZ < 0) {
      _paintArm(
        canvas,
        pivot: Offset(leftArmX, h * 0.655 + bodyBob),
        angle: leftAngle,
        length: h * 0.19,
        thickness: w * 0.092,
        isLeft: true,
      );
    }
    if (rightArmZ < 0) {
      _paintArm(
        canvas,
        pivot: Offset(rightArmX, h * 0.650 + bodyBob),
        angle: rightAngle,
        length: h * 0.20,
        thickness: w * 0.095,
        isLeft: false,
      );
    }

    // 3. Sculpted torso (front chest core OR genuine back detail!)
    _paintTorso(
      canvas,
      Offset(cx, h * 0.715 + bodyBob),
      w,
      h,
      breathe,
      sinY,
      cosY,
      isBack,
    );

    // Near-side arm in front of torso
    if (leftArmZ >= 0) {
      _paintArm(
        canvas,
        pivot: Offset(leftArmX, h * 0.655 + bodyBob),
        angle: leftAngle,
        length: h * 0.19,
        thickness: w * 0.095,
        isLeft: true,
      );
    }
    if (rightArmZ >= 0) {
      _paintArm(
        canvas,
        pivot: Offset(rightArmX, h * 0.650 + bodyBob),
        angle: rightAngle,
        length: h * 0.205,
        thickness: w * 0.098,
        isLeft: false,
      );
    }

    // Tails render IN FRONT of torso when viewing the back!
    if (isBack) drawTail();

    // 4. Soft chin separation wash (RadialGradient — zero blur filter!)
    final chinRect = Rect.fromCenter(
      center: Offset(cx, h * 0.605 + bodyBob),
      width: w * 0.30,
      height: h * 0.060,
    );
    canvas.drawOval(
      chinRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.28 : 0.12),
            Colors.transparent,
          ],
        ).createShader(chinRect),
    );

    // 5. Head assembly with cylindrical 360° projection
    final headCenter = Offset(cx, h * 0.385 + headBob + pitch * h * 0.04);
    canvas.save();
    canvas.translate(headCenter.dx, headCenter.dy + h * 0.12);
    canvas.rotate(headTilt);
    canvas.translate(-headCenter.dx, -(headCenter.dy + h * 0.12));

    // Back half of Astral tilted halo ring
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(canvas, headCenter, w, h, frontHalf: false, sinY: sinY);
    }

    // Accessories projected around head circumference
    _paintHeadAccessories(
      canvas,
      headCenter,
      w,
      h,
      earLag,
      sinY,
      cosY,
      isBack,
      backPass: true,
    );

    // Sculpted 3D pearl-ceramic helmet (adapts highlights with yaw!)
    final helmetW = w * (0.62 - sinY.abs() * 0.06);
    _paintHelmet(canvas, headCenter, helmetW, h * 0.39, sinY, isBack);

    if (!isBack && cosY > 0.08) {
      // Front obsidian visor sweeps smoothly around the curved helmet face!
      final visorW = w * 0.465 * cosY.clamp(0.18, 1.0);
      final visorOffsetX = sinY * w * 0.175;
      _paintVisorAndFace(
        canvas,
        center: Offset(
          headCenter.dx + visorOffsetX,
          headCenter.dy + h * 0.014 + pitch * h * 0.055,
        ),
        visorW: visorW,
        visorH: h * 0.242,
        facingScale: cosY.clamp(0.0, 1.0),
      );
    } else if (isBack) {
      // Genuine sculpted back-of-helmet panel seam & character detail!
      _paintHelmetBackDetail(canvas, headCenter, helmetW, h * 0.39, sinY);
    }

    // Foreground ears / side pods when facing viewer
    _paintHeadAccessories(
      canvas,
      headCenter,
      w,
      h,
      earLag,
      sinY,
      cosY,
      isBack,
      backPass: false,
    );

    // Front half of Astral tilted halo ring
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(canvas, headCenter, w, h, frontHalf: true, sinY: sinY);
    }

    canvas.restore();
    canvas.restore();

    // 6. Confetti / sparkle burst for Wave & Celebrate emotes!
    if (burstProgress > 0.01 && burstProgress < 0.99) {
      final count = activeEmote == MascotEmote.celebrate ? 8 : 5;
      _paintSparkleBurst(
        canvas,
        Offset(cx, h * 0.42 + headBob),
        w * 0.46,
        count,
      );
    }
  }

  void _paintHeadAccessories(
    Canvas canvas,
    Offset headCenter,
    double w,
    double h,
    double earLag,
    double sinY,
    double cosY,
    bool isBack, {
    required bool backPass,
  }) {
    if (backPass) {
      switch (style) {
        case AiMascotStyle.classic:
          _paintAeroAntenna(canvas, headCenter, w, h, earLag, sinY);
          _paintSidePods(
            canvas,
            headCenter,
            w,
            h,
            sinY,
            cosY,
            farSideOnly: true,
          );
        case AiMascotStyle.cat:
          if (!isBack) {
            _paintCatEars(canvas, headCenter, w, h, earLag, sinY, isBack);
          }
        case AiMascotStyle.dog:
          _paintSidePods(
            canvas,
            headCenter,
            w,
            h,
            sinY,
            cosY,
            subtle: true,
            farSideOnly: true,
          );
          if (!isBack) {
            _paintDogEars(canvas, headCenter, w, h, earLag, sinY, isBack);
          }
        case AiMascotStyle.astral:
          _paintSidePods(
            canvas,
            headCenter,
            w,
            h,
            sinY,
            cosY,
            farSideOnly: true,
          );
      }
    } else {
      switch (style) {
        case AiMascotStyle.classic:
          _paintSidePods(
            canvas,
            headCenter,
            w,
            h,
            sinY,
            cosY,
            farSideOnly: false,
          );
        case AiMascotStyle.cat:
          if (isBack) {
            _paintCatEars(canvas, headCenter, w, h, earLag, sinY, isBack);
          }
        case AiMascotStyle.dog:
          _paintSidePods(
            canvas,
            headCenter,
            w,
            h,
            sinY,
            cosY,
            subtle: true,
            farSideOnly: false,
          );
          if (isBack) {
            _paintDogEars(canvas, headCenter, w, h, earLag, sinY, isBack);
          }
        case AiMascotStyle.astral:
          _paintSidePods(
            canvas,
            headCenter,
            w,
            h,
            sinY,
            cosY,
            farSideOnly: false,
          );
      }
    }
  }

  void _paintBustOnly(
    Canvas canvas,
    double w,
    double h,
    double cx,
    double sinY,
    double cosY,
    bool isBack,
  ) {
    final headCenter = Offset(cx, h * 0.56);
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(
        canvas,
        headCenter,
        w * 1.15,
        h * 1.15,
        frontHalf: false,
        sinY: sinY,
      );
    }
    switch (style) {
      case AiMascotStyle.classic:
        _paintAeroAntenna(canvas, headCenter, w * 1.1, h * 1.05, 0.0, sinY);
      case AiMascotStyle.cat:
        _paintCatEars(
          canvas,
          headCenter,
          w * 1.18,
          h * 1.18,
          0.0,
          sinY,
          isBack,
        );
      case AiMascotStyle.dog:
        _paintDogEars(
          canvas,
          headCenter,
          w * 1.15,
          h * 1.15,
          0.0,
          sinY,
          isBack,
        );
      case AiMascotStyle.astral:
        break;
    }
    _paintHelmet(canvas, headCenter, w * 0.72, h * 0.52, sinY, isBack);
    if (!isBack) {
      _paintVisorAndFace(
        canvas,
        center: Offset(headCenter.dx, headCenter.dy + h * 0.015),
        visorW: w * 0.54,
        visorH: h * 0.31,
        facingScale: 1.0,
      );
    }
    if (style == AiMascotStyle.astral) {
      _paintAstralRing(
        canvas,
        headCenter,
        w * 1.15,
        h * 1.15,
        frontHalf: true,
        sinY: sinY,
      );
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
  }

  void _paintTorso(
    Canvas canvas,
    Offset center,
    double w,
    double h,
    double breathe,
    double sinY,
    double cosY,
    bool isBack,
  ) {
    final tw = w * (0.40 - sinY.abs() * 0.04) * breathe;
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
        rect.center.dx,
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

    // Soft zero-blur ground shadow oval directly under torso
    final shadowRect = Rect.fromCenter(
      center: Offset(center.dx, rect.bottom + h * 0.008),
      width: tw * 0.92,
      height: th * 0.30,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.22 : 0.09),
            Colors.transparent,
          ],
        ).createShader(shadowRect),
    );

    final lightShift = Alignment(-0.38 + sinY * 0.32, -0.45);
    canvas.drawPath(
      bodyPath,
      Paint()
        ..shader = RadialGradient(
          center: lightShift,
          radius: 1.05,
          colors: [_shellLight, _shellMid, _shellShade],
          stops: const [0.0, 0.56, 1.0],
        ).createShader(rect),
    );

    // Collar ring wraps cleanly around all 360°!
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
        ..color = accent.withValues(alpha: 0.75),
    );

    if (!isBack && cosY > 0.15) {
      // Front luminous chest core projected along cylinder
      final coreX = center.dx + sinY * tw * 0.32;
      final coreCenter = Offset(coreX, center.dy + th * 0.04);
      final pulse = 0.86 + 0.14 * math.sin(floatPhase * 1.4);
      final coreR = tw * 0.18 * pulse * cosY.clamp(0.45, 1.0);
      canvas.drawCircle(
        coreCenter,
        coreR * 1.6,
        Paint()
          ..shader =
              RadialGradient(
                colors: [
                  visorGlow.withValues(alpha: 0.42),
                  visorGlow.withValues(alpha: 0.0),
                ],
              ).createShader(
                Rect.fromCircle(center: coreCenter, radius: coreR * 1.6),
              ),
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
        coreR * 0.60,
        Colors.white.withValues(alpha: 0.92),
      );
    } else if (isBack) {
      // Genuine back-pack / character rear emblem!
      final backX = center.dx - sinY * tw * 0.28;
      final packRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(backX, center.dy + th * 0.02),
          width: tw * 0.56 * (-cosY).clamp(0.35, 1.0),
          height: th * 0.52,
        ),
        Radius.circular(tw * 0.14),
      );
      canvas.drawRRect(
        packRect,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color.lerp(accent, _shellLight, 0.35)!, accent],
          ).createShader(packRect.outerRect),
      );
      // Character-specific rear insignia on the pack
      final badgeColor = Colors.white.withValues(alpha: 0.88);
      switch (style) {
        case AiMascotStyle.classic:
          // Sleek twin power bars
          for (final dy in [-0.10, 0.08]) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromCenter(
                  center: Offset(backX, center.dy + th * dy),
                  width: packRect.width * 0.52,
                  height: th * 0.06,
                ),
                const Radius.circular(3),
              ),
              Paint()..color = visorGlow.withValues(alpha: 0.95),
            );
          }
        case AiMascotStyle.cat:
          _drawMiniHeart(canvas, packRect.center, tw * 0.10, badgeColor);
        case AiMascotStyle.dog:
          canvas.drawCircle(
            packRect.center,
            tw * 0.095,
            Paint()..color = brass,
          );
          canvas.drawCircle(
            packRect.center,
            tw * 0.045,
            Paint()..color = Colors.white.withValues(alpha: 0.85),
          );
        case AiMascotStyle.astral:
          _drawFourPointStar(canvas, packRect.center, tw * 0.13, visorGlow);
      }
    }

    canvas.drawPath(
      bodyPath,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(0.8, w * 0.008)
        ..color = Colors.white.withValues(alpha: isDark ? 0.24 : 0.62),
    );
  }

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

    // Zero-blur translucent shadow offset
    canvas.drawRRect(
      armRect.shift(Offset(isLeft ? -1.5 : 1.5, 2.0)),
      Paint()..color = Colors.black.withValues(alpha: isDark ? 0.18 : 0.07),
    );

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

    final cuffCenter = Offset(0, length * 0.80);
    canvas.drawCircle(
      cuffCenter,
      thickness * 0.42,
      Paint()
        ..shader =
            RadialGradient(
              center: const Alignment(-0.3, -0.3),
              colors: [Color.lerp(accent, Colors.white, 0.32)!, accent],
            ).createShader(
              Rect.fromCircle(center: cuffCenter, radius: thickness * 0.42),
            ),
    );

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

  void _paintCatTail(
    Canvas canvas,
    Offset base,
    double w,
    double h,
    double sinY,
    double cosY,
  ) {
    final swish = math.sin(floatPhase * 1.15 - 0.8) + burstProgress * 0.9;
    final dir = cosY < 0 ? 1.0 : -1.0;
    final start = Offset(base.dx + dir * w * 0.08, base.dy + h * 0.05);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..cubicTo(
        start.dx + dir * w * 0.20,
        start.dy + h * 0.04,
        start.dx + dir * w * 0.25 + swish * w * 0.055,
        start.dy - h * 0.11,
        start.dx + dir * w * 0.17 + swish * w * 0.085,
        start.dy - h * 0.17,
      );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.056
        ..strokeCap = StrokeCap.round
        ..color = accent,
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.020
        ..strokeCap = StrokeCap.round
        ..color = Colors.white.withValues(alpha: 0.35),
    );
  }

  void _paintDogTail(
    Canvas canvas,
    Offset base,
    double w,
    double h,
    double sinY,
    double cosY,
  ) {
    final speedBoost = activeEmote == MascotEmote.celebrate ? 3.0 : 1.45;
    final wag = math.sin(wavePhase * speedBoost) * 0.32;
    final dir = cosY < 0 ? 1.0 : -1.0;
    canvas.save();
    canvas.translate(base.dx + dir * w * 0.08, base.dy + h * 0.03);
    canvas.rotate(dir * 0.68 + wag);
    final tailRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(dir * w * 0.075, -h * 0.02),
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
    double h,
    double sinY,
    double cosY, {
    bool subtle = false,
    required bool farSideOnly,
  }) {
    final podW = w * (subtle ? 0.065 : 0.088);
    final podH = h * (subtle ? 0.10 : 0.145);
    for (final side in [-1.0, 1.0]) {
      final isNear = (side * sinY) < 0;
      if (farSideOnly && isNear) continue;
      if (!farSideOnly && !isNear) continue;

      final x = headCenter.dx + side * w * 0.31 * cosY.abs().clamp(0.28, 1.0);
      final podRect = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset(x, headCenter.dy + h * 0.015),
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
            colors: [Color.lerp(accent, Colors.white, 0.25)!, accent],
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
    double sinY,
  ) {
    final stemBase = Offset(
      headCenter.dx - sinY * w * 0.03,
      headCenter.dy - h * 0.18,
    );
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
    double sinY,
    bool isBack,
  ) {
    for (final side in [-1.0, 1.0]) {
      final twitch = side < 0 ? lag * 0.06 : -lag * 0.04;
      canvas.save();
      final base = Offset(
        headCenter.dx + side * w * 0.21 * (1.0 - sinY.abs() * 0.18),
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

      // Show pink inner ear only when facing forward (back is smooth ceramic!)
      if (!isBack) {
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
              colors: [Color.lerp(visorGlow, Colors.white, 0.25)!, accent],
            ).createShader(inner.getBounds()),
        );
      }

      canvas.restore();
    }
  }

  void _paintDogEars(
    Canvas canvas,
    Offset headCenter,
    double w,
    double h,
    double lag,
    double sinY,
    bool isBack,
  ) {
    for (final side in [-1.0, 1.0]) {
      final bounce = side * lag * 0.07;
      canvas.save();
      final hinge = Offset(
        headCenter.dx + side * w * 0.265 * (1.0 - sinY.abs() * 0.20),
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
            colors: isBack
                ? [accent, Color.lerp(accent, Colors.black, 0.18)!]
                : [Color.lerp(accent, _shellLight, 0.28)!, accent],
          ).createShader(earRect.outerRect),
      );
      canvas.drawLine(
        Offset(side * w * 0.01, h * 0.035),
        Offset(side * w * 0.025, h * 0.135),
        Paint()
          ..strokeWidth = w * 0.016
          ..strokeCap = StrokeCap.round
          ..color = Colors.white.withValues(alpha: isBack ? 0.18 : 0.35),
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
    required double sinY,
  }) {
    final ringCenter = Offset(headCenter.dx, headCenter.dy - h * 0.185);
    final ringRect = Rect.fromCenter(
      center: ringCenter,
      width: w * 0.66,
      height: h * 0.125,
    );

    canvas.save();
    canvas.translate(ringCenter.dx, ringCenter.dy);
    canvas.rotate(-0.14 + math.sin(floatPhase) * 0.04 + sinY * 0.08);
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
    double sinY,
    bool isBack,
  ) {
    final rect = Rect.fromCenter(center: center, width: width, height: height);
    final helmet = RRect.fromRectAndRadius(
      rect,
      Radius.circular(height * 0.46),
    );

    // Zero-blur floating depth oval
    final shadowRect = Rect.fromCenter(
      center: Offset(center.dx, center.dy + height * 0.09),
      width: width * 0.98,
      height: height * 0.98,
    );
    canvas.drawOval(
      shadowRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            Colors.black.withValues(alpha: isDark ? 0.28 : 0.10),
            Colors.transparent,
          ],
        ).createShader(shadowRect),
    );

    final lightCenter = Alignment(
      (-0.38 + sinY * 0.35).clamp(-0.8, 0.8),
      isBack ? -0.35 : -0.52,
    );
    canvas.drawRRect(
      helmet,
      Paint()
        ..shader = RadialGradient(
          center: lightCenter,
          radius: 1.15,
          colors: [_shellLight, _shellMid, _shellShade],
          stops: const [0.0, 0.58, 1.0],
        ).createShader(rect),
    );

    canvas.drawRRect(
      helmet,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, width * 0.014)
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: 0.88),
            accent.withValues(alpha: 0.32),
            accent.withValues(alpha: 0.62),
          ],
        ).createShader(rect),
    );

    // Glossy crown highlight sweeps smoothly with yaw!
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(
          center.dx - width * 0.16 + sinY * width * 0.10,
          center.dy - height * 0.34,
        ),
        width: width * 0.34,
        height: height * 0.105,
      ),
      Paint()..color = Colors.white.withValues(alpha: isBack ? 0.42 : 0.62),
    );
  }

  /// Genuine sculpted ceramic back-of-helmet panel detail seen when spinning
  /// around past `±90°`!
  void _paintHelmetBackDetail(
    Canvas canvas,
    Offset center,
    double width,
    double height,
    double sinY,
  ) {
    final seamX = center.dx - sinY * width * 0.24;
    // Fine vertical ceramic molding seam
    canvas.drawLine(
      Offset(seamX, center.dy - height * 0.34),
      Offset(seamX, center.dy + height * 0.36),
      Paint()
        ..strokeWidth = math.max(1.0, width * 0.012)
        ..color = _shellShade.withValues(alpha: 0.45),
    );
    // Horizontal neck accent band
    final bandRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(seamX, center.dy + height * 0.24),
        width: width * 0.46,
        height: height * 0.10,
      ),
      Radius.circular(height * 0.05),
    );
    canvas.drawRRect(bandRect, Paint()..color = accent.withValues(alpha: 0.72));
    // Small glowing rear status dot
    canvas.drawCircle(
      Offset(seamX, center.dy + height * 0.24),
      math.max(2.0, width * 0.032),
      Paint()..color = visorGlow,
    );
  }

  void _paintVisorAndFace(
    Canvas canvas, {
    required Offset center,
    required double visorW,
    required double visorH,
    required double facingScale,
  }) {
    final rect = Rect.fromCenter(center: center, width: visorW, height: visorH);
    final visor = RRect.fromRectAndRadius(rect, Radius.circular(visorH * 0.42));

    canvas.drawRRect(
      visor,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_visorTop, _visorBottom],
        ).createShader(rect),
    );

    canvas.drawRRect(
      visor,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(1.0, visorW * 0.022)
        ..color = visorGlow.withValues(alpha: 0.35),
    );

    if (facingScale < 0.24) return;

    canvas.save();
    canvas.clipRRect(visor);

    final eyeDx = visorW * 0.22;
    final eyeY = center.dy - visorH * 0.05;
    final eyeOpen = (1.0 - blinkFactor).clamp(0.08, 1.0);
    final shyBoost = expression == _MascotExpression.shy ? 0.58 : 0.34;

    // Zero-blur rosy cheeks using soft RadialGradient
    for (final side in [-1.0, 1.0]) {
      final cheekRect = Rect.fromCenter(
        center: Offset(
          center.dx + side * visorW * 0.30,
          center.dy + visorH * 0.18,
        ),
        width: visorW * 0.20,
        height: visorH * 0.18,
      );
      canvas.drawOval(
        cheekRect,
        Paint()
          ..shader = RadialGradient(
            colors: [
              const Color(0xFFF28B82).withValues(alpha: shyBoost),
              const Color(0xFFF28B82).withValues(alpha: 0.0),
            ],
          ).createShader(cheekRect),
      );
    }

    for (final side in [-1.0, 1.0]) {
      final ec = Offset(center.dx + side * eyeDx, eyeY);
      final isWinkingRight =
          activeEmote == MascotEmote.wave &&
          side > 0 &&
          emoteProgress > 0.2 &&
          emoteProgress < 0.75;

      if (expression == _MascotExpression.love && eyeOpen > 0.35) {
        _drawMiniHeart(canvas, ec, visorH * 0.17, const Color(0xFFFF7A8A));
      } else if (expression == _MascotExpression.celebrate) {
        // Joyful squinting ^ ^ cheer arcs!
        final cheerArc = Path()
          ..moveTo(ec.dx - visorW * 0.09, ec.dy + visorH * 0.06)
          ..quadraticBezierTo(
            ec.dx,
            ec.dy - visorH * 0.16,
            ec.dx + visorW * 0.09,
            ec.dy + visorH * 0.06,
          );
        canvas.drawPath(
          cheerArc,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = math.max(1.8, visorH * 0.09)
            ..strokeCap = StrokeCap.round
            ..color = visorGlow,
        );
      } else if (expression == _MascotExpression.sparkle &&
          !isWinkingRight &&
          eyeOpen > 0.35) {
        _drawFourPointStar(canvas, ec, visorH * 0.20, visorGlow);
      } else if (eyeOpen < 0.28 || isWinkingRight) {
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
      } else {
        final eh =
            visorH *
            (expression == _MascotExpression.attentive ? 0.34 : 0.30) *
            eyeOpen;
        final ew = visorW * 0.125;
        final eyeRect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: ec, width: ew, height: eh),
          Radius.circular(ew * 0.55),
        );
        // Zero-blur outer glow halo via inflated translucent rounded rect
        canvas.drawRRect(
          eyeRect.inflate(ew * 0.22),
          Paint()..color = visorGlow.withValues(alpha: 0.22),
        );
        canvas.drawRRect(eyeRect, Paint()..color = visorGlow);
        canvas.drawCircle(
          Offset(ec.dx - ew * 0.18, ec.dy - eh * 0.22),
          ew * 0.22,
          Paint()..color = Colors.white.withValues(alpha: 0.92),
        );
      }
    }

    final mouthY = center.dy + visorH * 0.19;
    final mouthPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.2, visorH * 0.055)
      ..strokeCap = StrokeCap.round
      ..color = visorGlow.withValues(alpha: 0.88);
    if (style == AiMascotStyle.cat) {
      final wPath = Path()
        ..moveTo(center.dx - visorW * 0.075, mouthY)
        ..quadraticBezierTo(
          center.dx - visorW * 0.036,
          mouthY + visorH * 0.08,
          center.dx,
          mouthY + visorH * 0.01,
        )
        ..quadraticBezierTo(
          center.dx + visorW * 0.036,
          mouthY + visorH * 0.08,
          center.dx + visorW * 0.075,
          mouthY,
        );
      canvas.drawPath(wPath, mouthPaint);
    } else if (expression == _MascotExpression.celebrate) {
      final openSmile = Path()
        ..moveTo(center.dx - visorW * 0.10, mouthY - visorH * 0.01)
        ..quadraticBezierTo(
          center.dx,
          mouthY + visorH * 0.16,
          center.dx + visorW * 0.10,
          mouthY - visorH * 0.01,
        )
        ..close();
      canvas.drawPath(
        openSmile,
        Paint()..color = visorGlow.withValues(alpha: 0.92),
      );
    } else {
      final smile = Path()
        ..moveTo(center.dx - visorW * 0.085, mouthY)
        ..quadraticBezierTo(
          center.dx,
          mouthY + visorH * 0.11,
          center.dx + visorW * 0.085,
          mouthY,
        );
      canvas.drawPath(smile, mouthPaint);
    }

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

  void _paintSparkleBurst(
    Canvas canvas,
    Offset center,
    double radius,
    int count,
  ) {
    final fade = (1.0 - burstProgress).clamp(0.0, 1.0);
    for (var i = 0; i < count; i++) {
      final angle = (i / count) * math.pi * 2 + orbitPhase * 0.4;
      final dist = radius * (0.72 + burstProgress * 0.48);
      final pos = Offset(
        center.dx + math.cos(angle) * dist,
        center.dy + math.sin(angle) * dist,
      );
      _drawFourPointStar(
        canvas,
        pos,
        math.max(3.5, radius * 0.14) * fade,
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
      old.yaw != yaw ||
      old.pitch != pitch ||
      old.expression != expression ||
      old.activeEmote != activeEmote ||
      old.emoteProgress != emoteProgress ||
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
/// full-body and bust-only sculpted companions with matched aspect ratio
/// (`1.12 : 1.24`) and smooth shadow transition.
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

    Widget paintPose(bool bust, {required bool drawShadow}) {
      final w = bust ? 68.0 : 72.0;
      final h = bust ? 75.3 : 79.7;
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
              yaw: 0.0,
              pitch: 0.0,
              expression: _MascotExpression.happy,
              activeEmote: MascotEmote.idle,
              emoteProgress: 0.0,
              burstProgress: 0.0,
              showShadow: drawShadow,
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
            return paintPose(toBust, drawShadow: !toBust);
          }
          final bustOpacity = toBust ? t : 1.0 - t;
          final fullOpacity = 1.0 - bustOpacity;
          return Stack(
            alignment: Alignment.center,
            children: [
              if (fullOpacity > 0.02)
                Opacity(
                  opacity: fullOpacity.clamp(0.0, 1.0),
                  child: paintPose(false, drawShadow: fullOpacity > 0.65),
                ),
              if (bustOpacity > 0.02)
                Opacity(
                  opacity: bustOpacity.clamp(0.0, 1.0),
                  child: paintPose(true, drawShadow: false),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Interactive **AiMascotCompanion** widget powered by [mascotStyleProvider].
class AiMascotCompanion extends ConsumerStatefulWidget {
  const AiMascotCompanion({
    this.size = 64,
    this.showSpeechBubble = false,
    this.showSwitcherBadge = false,
    this.isAppBarMode = false,
    this.enableHero = false,
    this.heroTag = 'ai-mascot-avatar-hero',
    this.autonomousEmotes = false,
    this.autonomousEmoteTab,
    this.onTap,
    super.key,
  });

  final double size;
  final bool showSpeechBubble;
  final bool showSwitcherBadge;
  final bool isAppBarMode;
  final bool enableHero;
  final String heroTag;
  final bool autonomousEmotes;
  final OwnerTab? autonomousEmoteTab;
  final VoidCallback? onTap;

  @override
  ConsumerState<AiMascotCompanion> createState() => _AiMascotCompanionState();
}

class _AiMascotCompanionState extends ConsumerState<AiMascotCompanion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bubbleCtrl;
  late final Animation<double> _bubbleFade;
  late final Animation<Offset> _bubbleSlide;

  static bool _hasGreetedThisSession = false;

  Timer? _initialTimer;
  Timer? _hideTimer;

  int _greetingIndex = 0;
  int _burstCount = 0;
  int _cueTrigger = 0;
  MascotEmote _cueEmote = MascotEmote.idle;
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

    if (widget.showSpeechBubble &&
        !widget.isAppBarMode &&
        !_hasGreetedThisSession) {
      _hasGreetedThisSession = true;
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
    HapticFeedback.mediumImpact();
    setState(() {
      _cueTrigger++;
      _cueEmote = _cueTrigger.isEven ? MascotEmote.spin360 : MascotEmote.peek;
    });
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
      createRectTween: (begin, end) =>
          MaterialRectArcTween(begin: begin, end: end),
      flightShuttleBuilder:
          (
            flightContext,
            animation,
            flightDirection,
            fromHeroContext,
            toHeroContext,
          ) {
            final fromIsBust =
                fromHeroContext
                    .findAncestorWidgetOfExactType<AiMascotCompanion>()
                    ?.isAppBarMode ??
                isBust;
            final toIsBust =
                toHeroContext
                    .findAncestorWidgetOfExactType<AiMascotCompanion>()
                    ?.isAppBarMode ??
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
                emote: _cueEmote,
                emoteTrigger: _cueTrigger,
                autonomousEmotes: widget.autonomousEmotes,
                autonomousEmoteTab: widget.autonomousEmoteTab,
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
            right: widget.size * 0.72,
            bottom: widget.size * 0.86,
            child: IgnorePointer(
              child: SlideTransition(
                position: _bubbleSlide,
                child: FadeTransition(
                  opacity: _bubbleFade,
                  child: Container(
                    constraints: const BoxConstraints(maxWidth: 185),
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
                      border: Border.all(color: accent.withValues(alpha: 0.45)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: brightness == Brightness.dark ? 0.35 : 0.08,
                          ),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Text(
                      greeting,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: scheme.onSurface,
                        height: 1.25,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (_) => setState(() => _pressed = true),
          onTapUp: (_) => setState(() => _pressed = false),
          onTapCancel: () => setState(() => _pressed = false),
          onLongPress: _openSwitcher,
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => _burstCount++);
            widget.onTap?.call();
          },
          child: mascotWidget,
        ),
        if (widget.showSwitcherBadge)
          Positioned(
            right: -2,
            bottom: 4,
            child: GestureDetector(
              onTap: _openSwitcher,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest,
                  shape: BoxShape.circle,
                  border: Border.all(color: accent.withValues(alpha: 0.55)),
                ),
                child: Icon(Icons.swap_horiz_rounded, size: 14, color: accent),
              ),
            ),
          ),
      ],
    );
  }
}
