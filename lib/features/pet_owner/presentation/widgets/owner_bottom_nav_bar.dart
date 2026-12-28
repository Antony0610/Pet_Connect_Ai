import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/core/theme/tokens/app_icon_sizes.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/utils/extensions/context_extensions.dart';
import 'package:petconnect_ai/router/route_paths.dart';

/// The five primary destinations of the Pet Owner portal.
enum OwnerTab {
  home(
    label: 'Home',
    icon: Icons.home_outlined,
    activeIcon: Icons.home_rounded,
    routeName: RouteNames.ownerHome,
  ),
  pets(
    label: 'My Pets',
    icon: Icons.pets_outlined,
    activeIcon: Icons.pets_rounded,
    routeName: RouteNames.ownerPets,
  ),
  community(
    label: 'Community',
    icon: Icons.groups_outlined,
    activeIcon: Icons.groups_rounded,
    routeName: RouteNames.ownerCommunity,
  ),
  collar(
    label: 'Collar',
    icon: Icons.podcasts_outlined,
    activeIcon: Icons.podcasts_rounded,
    routeName: RouteNames.ownerCollar,
  ),
  profile(
    label: 'Profile',
    icon: Icons.person_outline_rounded,
    activeIcon: Icons.person_rounded,
    routeName: RouteNames.ownerProfile,
  );

  const OwnerTab({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.routeName,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final String routeName;
}

/// Floating frosted-paper bottom navigation bar with a **sliding spring pill**
/// indicator that glides smoothly from the previously active tab index even
/// when screens mount separate [OwnerScaffold] instances.
class OwnerBottomNavBar extends StatefulWidget {
  const OwnerBottomNavBar({
    required this.currentTab,
    required this.onTabSelected,
    super.key,
  });

  final OwnerTab currentTab;
  final ValueChanged<OwnerTab> onTabSelected;

  @override
  State<OwnerBottomNavBar> createState() => _OwnerBottomNavBarState();
}

class _OwnerBottomNavBarState extends State<OwnerBottomNavBar> {
  static int _lastKnownIndex = 0;
  late int _displayIndex;

  @override
  void initState() {
    super.initState();
    final targetIndex = OwnerTab.values.indexOf(widget.currentTab);
    _displayIndex = _lastKnownIndex;
    if (_displayIndex != targetIndex) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() {
          _displayIndex = targetIndex;
          _lastKnownIndex = targetIndex;
        });
      });
    }
  }

  @override
  void didUpdateWidget(covariant OwnerBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final targetIndex = OwnerTab.values.indexOf(widget.currentTab);
    if (oldWidget.currentTab != widget.currentTab) {
      _displayIndex = targetIndex;
      _lastKnownIndex = targetIndex;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final palette = PortalPalettes.of(AppPortal.petOwner);
    final brightness = context.theme.brightness;
    final reduced = AppDurations.prefersReducedMotion(context);
    final tabCount = OwnerTab.values.length;

    return SafeArea(
      top: false,
      bottom: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          0,
          AppSpacing.md,
          AppSpacing.md,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: AppRadius.brPill,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(
                  alpha: brightness == Brightness.dark ? 0.35 : 0.08,
                ),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: AppRadius.brPill,
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
              child: Container(
                height: 64,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLowest.withValues(alpha: 0.90),
                  borderRadius: AppRadius.brPill,
                  border: Border.all(
                    color: scheme.outlineVariant.withValues(alpha: 0.8),
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final itemWidth = constraints.maxWidth / tabCount;
                    return Stack(
                      children: [
                        // Sliding active pill indicator (glides from prior tab!)
                        AnimatedPositioned(
                          duration: reduced
                              ? Duration.zero
                              : AppDurations.medium2,
                          curve: AppDurations.standard,
                          left: itemWidth * _displayIndex,
                          top: 0,
                          bottom: 0,
                          width: itemWidth,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: palette.accentContainer(brightness),
                              borderRadius: AppRadius.brPill,
                            ),
                          ),
                        ),
                        // Interactive tab items
                        Row(
                          children: [
                            for (final tab in OwnerTab.values)
                              _OwnerNavItem(
                                tab: tab,
                                isActive: tab == widget.currentTab,
                                activeColor: palette.onAccentContainer(
                                  brightness,
                                ),
                                onTap: () {
                                  if (tab != widget.currentTab) {
                                    HapticFeedback.selectionClick();
                                  }
                                  widget.onTabSelected(tab);
                                },
                              ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OwnerNavItem extends StatelessWidget {
  const _OwnerNavItem({
    required this.tab,
    required this.isActive,
    required this.activeColor,
    required this.onTap,
  });

  final OwnerTab tab;
  final bool isActive;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final reduced = AppDurations.prefersReducedMotion(context);
    final color = isActive ? activeColor : scheme.onSurfaceVariant;

    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Center(
          child: AnimatedScale(
            scale: isActive ? 1.0 : 0.94,
            duration: reduced ? Duration.zero : AppDurations.short4,
            curve: AppDurations.standard,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedSwitcher(
                  duration: reduced ? Duration.zero : AppDurations.short4,
                  child: Icon(
                    isActive ? tab.activeIcon : tab.icon,
                    key: ValueKey('${tab.name}-$isActive'),
                    color: color,
                    size: AppIconSizes.md,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tab.label,
                    maxLines: 1,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: color,
                      fontSize: 10.5,
                      letterSpacing: -0.1,
                      fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
