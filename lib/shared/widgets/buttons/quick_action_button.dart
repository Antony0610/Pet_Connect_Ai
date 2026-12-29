import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';

/// Resolved Light/Dark mineral-pigment token pair for Quick Action tiles and
/// portal module pills (every dark icon clears WCAG 6.7–8.9:1 on its fill).
@immutable
class QuickActionTone {
  const QuickActionTone({
    required this.fill,
    required this.border,
    required this.icon,
    required this.badgeBackground,
    required this.badgeForeground,
  });

  final Color fill;
  final Color border;
  final Color icon;
  final Color badgeBackground;
  final Color badgeForeground;
}

/// Resolves a rich, lifted Clinical Herbarium mineral-pigment pairing from
/// [baseAccent] for both Light ("Warm Bone") and Dark ("Obsidian Pine") modes.
QuickActionTone resolveQuickActionTone(
  Color baseAccent, {
  required bool isDark,
  bool isDanger = false,
}) {
  final int argb = isDanger ? 0xFFC2512D : baseAccent.toARGB32();
  return switch (argb) {
    // Pine (Health / Safe Zones / Create Post / Patient Registry)
    0xFF0F4C3A || 0xFF059669 || 0xFF10B981 =>
      isDark
          ? const QuickActionTone(
              fill: Color(0xFF152822),
              border: Color(0xFF2F5C4D),
              icon: Color(0xFF6ED3AE),
              badgeBackground: Color(0xFF5CC4A0),
              badgeForeground: Color(0xFF072B20),
            )
          : const QuickActionTone(
              fill: Color(0xFFE6F1EC),
              border: Color(0xFFB8D6C8),
              icon: Color(0xFF0C3F30),
              badgeBackground: Color(0xFF0C3F30),
              badgeForeground: Colors.white,
            ),
    // Slate (Community / Medical History / Scanner / Staff)
    0xFF1E4E79 || 0xFF3B82F6 || 0xFF2563EB =>
      isDark
          ? const QuickActionTone(
              fill: Color(0xFF152230),
              border: Color(0xFF2D4C6E),
              icon: Color(0xFF7AB3E8),
              badgeBackground: Color(0xFF7AB3E8),
              badgeForeground: Color(0xFF0B1E33),
            )
          : const QuickActionTone(
              fill: Color(0xFFE7EFF6),
              border: Color(0xFFB9CFE3),
              icon: Color(0xFF184166),
              badgeBackground: Color(0xFF184166),
              badgeForeground: Colors.white,
            ),
    // Teal (Smart Collar / Radar / Growth / System Health)
    0xFF165B6B || 0xFF06B6D4 || 0xFF0284C7 =>
      isDark
          ? const QuickActionTone(
              fill: Color(0xFF13262B),
              border: Color(0xFF2B5660),
              icon: Color(0xFF62C7DB),
              badgeBackground: Color(0xFF62C7DB),
              badgeForeground: Color(0xFF08242B),
            )
          : const QuickActionTone(
              fill: Color(0xFFE5F2F4),
              border: Color(0xFFB4D7DF),
              icon: Color(0xFF114A57),
              badgeBackground: Color(0xFF114A57),
              badgeForeground: Colors.white,
            ),
    // Plum (AI Hub / Adopt / Gallery / Moderation)
    0xFF6D3B5E || 0xFFEC4899 =>
      isDark
          ? const QuickActionTone(
              fill: Color(0xFF271A25),
              border: Color(0xFF5A3955),
              icon: Color(0xFFD696C3),
              badgeBackground: Color(0xFFD696C3),
              badgeForeground: Color(0xFF2E1025),
            )
          : const QuickActionTone(
              fill: Color(0xFFF2E9EF),
              border: Color(0xFFD7BECF),
              icon: Color(0xFF5C314F),
              badgeBackground: Color(0xFF5C314F),
              badgeForeground: Colors.white,
            ),
    // Indigo (Alerts / Events / Vault / Rx / Analytics)
    0xFF3F4D7A || 0xFF8B5CF6 || 0xFF7C3AED =>
      isDark
          ? const QuickActionTone(
              fill: Color(0xFF1B2030),
              border: Color(0xFF3B466C),
              icon: Color(0xFF9AAAE0),
              badgeBackground: Color(0xFF9AAAE0),
              badgeForeground: Color(0xFF131B38),
            )
          : const QuickActionTone(
              fill: Color(0xFFE9ECF5),
              border: Color(0xFFC3CBE2),
              icon: Color(0xFF344168),
              badgeBackground: Color(0xFF344168),
              badgeForeground: Colors.white,
            ),
    // Brass (Disease AI / Treatment / Diagnostics / Triage)
    0xFF9A6F22 || 0xFFF59E0B =>
      isDark
          ? const QuickActionTone(
              fill: Color(0xFF2A2212),
              border: Color(0xFF5E4A21),
              icon: Color(0xFFE5BE67),
              badgeBackground: Color(0xFFE0BA68),
              badgeForeground: Color(0xFF3A2806),
            )
          : const QuickActionTone(
              fill: Color(0xFFF6EFE0),
              border: Color(0xFFE0CEA2),
              icon: Color(0xFF7A5616),
              badgeBackground: Color(0xFF7A5616),
              badgeForeground: Colors.white,
            ),
    // Terracotta (SOS / Lost Mode / Book Consultation / Security)
    0xFFC2512D || 0xFFEF4444 || 0xFFE11D48 || 0xFFDC2626 =>
      isDark
          ? const QuickActionTone(
              fill: Color(0xFF2E1813),
              border: Color(0xFF6E3426),
              icon: Color(0xFFF08A65),
              badgeBackground: Color(0xFFF08A65),
              badgeForeground: Color(0xFF451404),
            )
          : const QuickActionTone(
              fill: Color(0xFFF9E6DF),
              border: Color(0xFFE5B8A8),
              icon: Color(0xFF9C3A1D),
              badgeBackground: Color(0xFF9C3A1D),
              badgeForeground: Colors.white,
            ),
    // Sage Iron (History / Audit) & graceful fallback for custom accents
    _ =>
      isDark
          ? QuickActionTone(
              fill: Color.alphaBlend(
                baseAccent.withValues(alpha: 0.24),
                const Color(0xFF161D19),
              ),
              border: Color.alphaBlend(
                baseAccent.withValues(alpha: 0.45),
                const Color(0xFF2E3A34),
              ),
              icon:
                  Color.lerp(baseAccent, const Color(0xFFF2EFE8), 0.56) ??
                  const Color(0xFFA8BDAF),
              badgeBackground:
                  Color.lerp(baseAccent, const Color(0xFFF2EFE8), 0.50) ??
                  const Color(0xFFA8BDAF),
              badgeForeground: const Color(0xFF16201A),
            )
          : QuickActionTone(
              fill: Color.alphaBlend(
                baseAccent.withValues(alpha: 0.11),
                const Color(0xFFFCFBF7),
              ),
              border: Color.alphaBlend(
                baseAccent.withValues(alpha: 0.28),
                const Color(0xFFFCFBF7),
              ),
              icon:
                  Color.lerp(baseAccent, const Color(0xFF171916), 0.16) ??
                  baseAccent,
              badgeBackground:
                  Color.lerp(baseAccent, const Color(0xFF171916), 0.18) ??
                  baseAccent,
              badgeForeground: Colors.white,
            ),
  };
}

/// Spec for a Quick Action item across the app.
class QuickActionItemSpec {
  const QuickActionItemSpec({
    required this.title,
    required this.icon,
    required this.gradientColors,
    required this.onTap,
    this.badgeText,
    this.isDanger = false,
  });

  final String title;
  final IconData icon;
  final List<Color> gradientColors;
  final VoidCallback onTap;
  final String? badgeText;
  final bool isDanger;
}

/// Tactile Clinical Herbarium quick action tile: single unified mineral-tinted
/// surface with crisp border, luminous WCAG-verified icon & badge, natural
/// wrapping caption, and zero double-`GestureDetector` tap lag.
class QuickActionButton extends StatelessWidget {
  const QuickActionButton({
    super.key,
    required this.title,
    required this.icon,
    required this.gradientColors,
    required this.onTap,
    this.badgeText,
    this.isDanger = false,
    this.iconSize = 24,
    this.containerSize = 52,
    this.isCardTile = true,
    this.minHeight,
  });

  factory QuickActionButton.fromSpec(
    QuickActionItemSpec spec, {
    double? containerSize,
    double? iconSize,
    bool isCardTile = true,
    double? minHeight,
  }) {
    return QuickActionButton(
      title: spec.title,
      icon: spec.icon,
      gradientColors: spec.gradientColors,
      onTap: spec.onTap,
      badgeText: spec.badgeText,
      isDanger: spec.isDanger,
      containerSize: containerSize ?? 52,
      iconSize: iconSize ?? 24,
      isCardTile: isCardTile,
      minHeight: minHeight,
    );
  }

  final String title;
  final IconData icon;
  final List<Color> gradientColors;
  final VoidCallback onTap;
  final String? badgeText;
  final bool isDanger;
  final double iconSize;
  final double containerSize;
  final bool isCardTile;
  final double? minHeight;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final baseAccent = gradientColors.isNotEmpty
        ? gradientColors.first
        : scheme.primary;
    final tone = resolveQuickActionTone(
      baseAccent,
      isDark: isDark,
      isDanger: isDanger,
    );

    final hasBadge = badgeText != null && badgeText!.isNotEmpty;
    final effectiveIconSize = iconSize.clamp(20.0, 28.0);
    // Normalize single-line whitespace unless caller explicitly relies on wrap.
    final displayTitle = title.replaceAll('\n', ' ').replaceAll('  ', ' ');

    final tileBody = ConstrainedBox(
      constraints: BoxConstraints(minHeight: minHeight ?? 88),
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, hasBadge ? 18 : 12, 8, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, color: tone.icon, size: effectiveIconSize),
                  const SizedBox(height: 7),
                  Text(
                    displayTitle,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: AppTypography.semiBold,
                      fontSize: 11.8,
                      letterSpacing: -0.1,
                      height: 1.2,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (hasBadge)
            Positioned(
              top: 6,
              right: 6,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5.5,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: tone.badgeBackground,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: tone.fill, width: 1),
                ),
                child: Text(
                  badgeText!,
                  style: TextStyle(
                    color: tone.badgeForeground,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.3,
                    height: 1.0,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    return Material(
      color: isCardTile ? tone.fill : Colors.transparent,
      shape: isCardTile
          ? RoundedRectangleBorder(
              borderRadius: AppRadius.brCard,
              side: BorderSide(color: tone.border, width: 1.0),
            )
          : const RoundedRectangleBorder(borderRadius: AppRadius.brCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          onTap();
          HapticFeedback.selectionClick();
        },
        child: tileBody,
      ),
    );
  }
}

/// A responsive, single-pass Quick Actions Grid driven strictly by
/// `constraints.maxWidth` (never global `MediaQuery` width, so desktop side
/// rails stay balanced and 360px phones never squeeze 4 tiny tiles per row).
class QuickActionsGridContainer extends StatelessWidget {
  const QuickActionsGridContainer({
    super.key,
    required this.items,
    this.crossAxisCount = 3,
    this.tabletCrossAxisCount = 6,
    this.containerSize = 54,
    this.iconSize = 24,
    this.padding,
    this.mainAxisSpacing = 10,
    this.crossAxisSpacing = 10,
  });

  final List<QuickActionItemSpec> items;
  final int crossAxisCount;
  final int tabletCrossAxisCount;
  final double containerSize;
  final double iconSize;
  final EdgeInsetsGeometry? padding;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  int _resolveCols(double maxWidth) {
    if (maxWidth >= 680) {
      return items.length == 4
          ? 4
          : tabletCrossAxisCount.clamp(2, items.length);
    }
    if (maxWidth >= 420) {
      return items.length == 4 ? 4 : crossAxisCount.clamp(2, 4);
    }
    // Narrow phones (<420px): keep tile width >= 96px — never cram 4 cols!
    if (items.length == 4 || crossAxisCount >= 4) {
      return 2;
    }
    return crossAxisCount.clamp(2, 3);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cols = _resolveCols(constraints.maxWidth);
          final tileHeight = items.length == 4 && cols == 2 ? 90.0 : 94.0;
          final rows = <Widget>[];
          for (var i = 0; i < items.length; i += cols) {
            final end = (i + cols < items.length) ? i + cols : items.length;
            final rowItems = items.sublist(i, end);

            rows.add(
              Row(
                children: [
                  for (var j = 0; j < rowItems.length; j++) ...[
                    if (j > 0) SizedBox(width: crossAxisSpacing),
                    Expanded(
                      child: SizedBox(
                        height: tileHeight,
                        child: QuickActionButton.fromSpec(
                          rowItems[j],
                          containerSize: containerSize,
                          iconSize: iconSize,
                          isCardTile: true,
                          minHeight: tileHeight,
                        ),
                      ),
                    ),
                  ],
                  for (var k = 0; k < (cols - rowItems.length); k++) ...[
                    SizedBox(width: crossAxisSpacing),
                    const Expanded(child: SizedBox()),
                  ],
                ],
              ),
            );

            if (end < items.length) {
              rows.add(SizedBox(height: mainAxisSpacing));
            }
          }

          return Column(mainAxisSize: MainAxisSize.min, children: rows);
        },
      ),
    );
  }
}
