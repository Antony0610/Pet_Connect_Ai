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

/// Tactile Clinical Herbarium quick action tile with restrained tonal icon
/// well, hairline border, crisp press-scale micro-interaction, and luminance-
/// safe icon contrast in both light and dark modes (zero glossy neon gradients).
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

    // Ensure readable icon glyph against the soft tonal container in both themes.
    final iconColor = isDark
        ? (Color.lerp(baseAccent, Colors.white, 0.25) ?? baseAccent)
        : (Color.lerp(baseAccent, const Color(0xFF171916), 0.24) ?? baseAccent);
    final wellColor = baseAccent.withValues(alpha: isDark ? 0.18 : 0.12);
    final wellBorder = baseAccent.withValues(alpha: isDark ? 0.34 : 0.22);

    final isCompact = widget.containerSize <= 48;
    final content = Padding(
      padding: EdgeInsets.symmetric(
        vertical: isCompact ? 8 : 14,
        horizontal: isCompact ? 4 : 6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: widget.containerSize,
                height: widget.containerSize,
                decoration: BoxDecoration(
                  color: wellColor,
                  borderRadius: BorderRadius.circular(isCompact ? 14 : 16),
                  border: Border.all(color: wellBorder, width: 1.0),
                ),
                child: Center(
                  child: Icon(
                    widget.icon,
                    color: iconColor,
                    size: widget.iconSize,
                  ),
                ),
              ),
              if (widget.badgeText != null && widget.badgeText!.isNotEmpty)
                Positioned(
                  top: -5,
                  right: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: widget.isDanger ? scheme.error : scheme.primary,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: scheme.surfaceContainerLowest,
                        width: 1.5,
                      ),
                    ),
                    child: Text(
                      widget.badgeText!,
                      style: TextStyle(
                        color: widget.isDanger
                            ? scheme.onError
                            : scheme.onPrimary,
                        fontSize: isCompact ? 8 : 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: isCompact ? 6 : 10),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: isCompact ? 26 : 32),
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
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );

    final interactive = GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) => setState(() => _pressed = false),
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed ? 0.96 : 1.0,
        duration: reduced ? Duration.zero : AppDurations.short2,
        curve: AppDurations.standard,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.lightImpact();
              widget.onTap();
            },
            borderRadius: BorderRadius.circular(AppRadius.lg),
            child: content,
          ),
        ),
      ),
    );

    if (widget.isCardTile) {
      return DecoratedBox(
        decoration: BoxDecoration(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(
            color: scheme.outlineVariant.withValues(alpha: 0.55),
            width: 1.0,
          ),
        ),
        child: interactive,
      );
    }

    return interactive;
  }
}

/// A responsive, balanced Quick Actions Grid container distributing tiles
/// into uniform columns.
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
