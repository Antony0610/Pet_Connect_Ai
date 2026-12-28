import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';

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

/// Tactile Clinical Herbarium quick action tile: a single unified softly
/// tinted surface with hairline border, bare centered icon + caption, inset
/// corner badge, crisp press-scale micro-interaction, and luminance-safe icon
/// contrast in both light and dark modes.
class QuickActionButton extends StatefulWidget {
  const QuickActionButton({
    super.key,
    required this.title,
    required this.icon,
    required this.gradientColors,
    required this.onTap,
    this.badgeText,
    this.isDanger = false,
    this.iconSize = 26,
    this.containerSize = 52,
    this.isCardTile = true,
  });

  factory QuickActionButton.fromSpec(
    QuickActionItemSpec spec, {
    double? containerSize,
    double? iconSize,
    bool isCardTile = true,
  }) {
    return QuickActionButton(
      title: spec.title,
      icon: spec.icon,
      gradientColors: spec.gradientColors,
      onTap: spec.onTap,
      badgeText: spec.badgeText,
      isDanger: spec.isDanger,
      containerSize: containerSize ?? 52,
      iconSize: iconSize ?? 26,
      isCardTile: isCardTile,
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

  @override
  State<QuickActionButton> createState() => _QuickActionButtonState();
}

class _QuickActionButtonState extends State<QuickActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final reduced = AppDurations.prefersReducedMotion(context);

    final baseAccent = widget.isDanger
        ? scheme.error
        : (widget.gradientColors.isNotEmpty
              ? widget.gradientColors.first
              : scheme.primary);

    // Ensure readable icon glyph against the single tinted tile in both themes.
    final iconColor = isDark
        ? (Color.lerp(baseAccent, Colors.white, 0.34) ?? baseAccent)
        : (Color.lerp(baseAccent, const Color(0xFF171916), 0.16) ?? baseAccent);
    final tileFill = widget.isDanger
        ? scheme.errorContainer.withValues(alpha: isDark ? 0.36 : 0.52)
        : baseAccent.withValues(alpha: isDark ? 0.15 : 0.085);
    final tileBorder = baseAccent.withValues(alpha: isDark ? 0.32 : 0.20);

    final isTight = widget.containerSize <= 42;
    final isCompact = widget.containerSize <= 48;
    final hasBadge = widget.badgeText != null && widget.badgeText!.isNotEmpty;
    final effectiveIconSize = isTight
        ? widget.iconSize.clamp(18.0, 22.0)
        : (isCompact ? widget.iconSize.clamp(20.0, 24.0) : widget.iconSize);

    final tileBody = Stack(
      children: [
        Center(
          child: Padding(
            padding: EdgeInsets.symmetric(
              vertical: isTight ? 8 : (isCompact ? 11 : 14),
              horizontal: isCompact ? 5 : 8,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(widget.icon, color: iconColor, size: effectiveIconSize),
                SizedBox(height: isTight ? 5 : (isCompact ? 6 : 8)),
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: isTight ? 24 : (isCompact ? 26 : 30),
                  ),
                  child: Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: AppTypography.semiBold,
                      fontSize: isCompact ? 10.5 : 12,
                      letterSpacing: -0.1,
                      height: 1.18,
                    ),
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
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
              decoration: BoxDecoration(
                color: widget.isDanger
                    ? scheme.error
                    : (Color.lerp(baseAccent, const Color(0xFF171916), 0.16) ??
                          baseAccent),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                widget.badgeText!,
                style: TextStyle(
                  color: widget.isDanger ? scheme.onError : Colors.white,
                  fontSize: isCompact ? 8 : 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.25,
                ),
              ),
            ),
          ),
      ],
    );

    final materialTile = Material(
      color: widget.isCardTile ? tileFill : Colors.transparent,
      shape: widget.isCardTile
          ? RoundedRectangleBorder(
              borderRadius: AppRadius.brCard,
              side: BorderSide(color: tileBorder, width: 1.0),
            )
          : const RoundedRectangleBorder(borderRadius: AppRadius.brCard),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          HapticFeedback.lightImpact();
          widget.onTap();
        },
        child: tileBody,
      ),
    );

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: reduced ? Duration.zero : AppDurations.short2,
        curve: AppDurations.standard,
        child: materialTile,
      ),
    );
  }
}

/// A responsive, balanced Quick Actions Grid container distributing tiles
/// into uniform equal-height columns.
class QuickActionsGridContainer extends StatelessWidget {
  const QuickActionsGridContainer({
    super.key,
    required this.items,
    this.crossAxisCount = 3,
    this.tabletCrossAxisCount = 6,
    this.containerSize = 54,
    this.iconSize = 26,
    this.padding,
    this.mainAxisSpacing = 12,
    this.crossAxisSpacing = 12,
  });

  final List<QuickActionItemSpec> items;
  final int crossAxisCount;
  final int tabletCrossAxisCount;
  final double containerSize;
  final double iconSize;
  final EdgeInsetsGeometry? padding;
  final double mainAxisSpacing;
  final double crossAxisSpacing;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isDesktop = width >= 768;
    final cols = isDesktop ? tabletCrossAxisCount : crossAxisCount;

    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final rows = <Widget>[];
          for (var i = 0; i < items.length; i += cols) {
            final end = (i + cols < items.length) ? i + cols : items.length;
            final rowItems = items.sublist(i, end);

            rows.add(
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var j = 0; j < rowItems.length; j++) ...[
                      if (j > 0) SizedBox(width: crossAxisSpacing),
                      Expanded(
                        child: QuickActionButton.fromSpec(
                          rowItems[j],
                          containerSize: containerSize,
                          iconSize: iconSize,
                          isCardTile: true,
                        ),
                      ),
                    ],
                    for (var k = 0; k < (cols - rowItems.length); k++) ...[
                      SizedBox(width: crossAxisSpacing),
                      const Expanded(child: SizedBox()),
                    ],
                  ],
                ),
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
