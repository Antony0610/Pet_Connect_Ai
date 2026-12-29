import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_ai_fab.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_bottom_nav_bar.dart';
import 'package:petconnect_ai/router/route_paths.dart';

/// Inherited notification hook allowing tab screens inside [OwnerPortalShell]
/// to forward scroll visibility changes up to the single persistent AI FAB
/// without mounting duplicate bottom bars or duplicate mascot FABs.
class OwnerPortalShellScope extends InheritedWidget {
  const OwnerPortalShellScope({
    required this.activeTab,
    required this.onFabVisibilityChanged,
    required super.child,
    super.key,
  });

  final OwnerTab activeTab;
  final ValueChanged<bool> onFabVisibilityChanged;

  static OwnerPortalShellScope? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<OwnerPortalShellScope>();

  @override
  bool updateShouldNotify(covariant OwnerPortalShellScope oldWidget) =>
      oldWidget.activeTab != activeTab ||
      oldWidget.onFabVisibilityChanged != onFabVisibilityChanged;
}

/// Persistent shell for the 5 primary Pet Owner tabs (`Home`, `My Pets`,
/// `Community`, `Collar`, `Profile`).
///
/// Hosts **one** [OwnerBottomNavBar] and **one** [OwnerAiFab] across all tabs:
/// switching tabs never tears down or re-creates `MascotOrb3D`, eliminates
/// unintended tab-to-tab `Hero` flights and shadow pops, keeps ambient motion
/// continuous at its live phase, and lets the nav pill glide natively.
class OwnerPortalShell extends StatefulWidget {
  const OwnerPortalShell({
    required this.navigationShell,
    super.key,
  });

  final StatefulNavigationShell navigationShell;

  @override
  State<OwnerPortalShell> createState() => _OwnerPortalShellState();
}

class _OwnerPortalShellState extends State<OwnerPortalShell> {
  bool _isFabVisible = true;

  void _setFabVisible(bool visible) {
    if (_isFabVisible == visible) return;
    setState(() => _isFabVisible = visible);
  }

  void _onTabSelected(OwnerTab tab) {
    final index = OwnerTab.values.indexOf(tab);
    final isSame = index == widget.navigationShell.currentIndex;
    if (!_isFabVisible) {
      setState(() => _isFabVisible = true);
    }
    widget.navigationShell.goBranch(
      index,
      initialLocation: isSame,
    );
  }

  void _openAiAssistant() {
    context.pushNamed(RouteNames.ownerAiChat);
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = widget.navigationShell.currentIndex;
    final currentTab = OwnerTab.values[currentIndex];
    final isMobile = AppBreakpoints.isMobile(MediaQuery.sizeOf(context).width);
    // My Pets renders its own "Add Pet" OwnerActionFab inside its scaffold.
    final showMascotFab = currentTab != OwnerTab.pets;
    final effectiveVisible = showMascotFab && _isFabVisible;

    return OwnerPortalShellScope(
      activeTab: currentTab,
      onFabVisibilityChanged: _setFabVisible,
      child: Scaffold(
        extendBody: true,
        body: widget.navigationShell,
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
        floatingActionButton: Padding(
          padding: EdgeInsets.only(
            bottom: isMobile ? 8 : 18,
            right: isMobile ? 2 : 6,
          ),
          child: IgnorePointer(
            ignoring: !effectiveVisible,
            child: AnimatedSlide(
              offset: effectiveVisible ? Offset.zero : const Offset(0, 1.8),
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeInOutCubic,
              child: AnimatedOpacity(
                opacity: effectiveVisible ? 1.0 : 0.0,
                duration: const Duration(milliseconds: 180),
                // Keep the mascot mounted across tab switches so its ticker
                // never resets; pause TickerMode & Hero while hidden/off-screen.
                child: TickerMode(
                  enabled: effectiveVisible,
                  child: HeroMode(
                    enabled: effectiveVisible,
                    child: RepaintBoundary(
                      child: OwnerAiFab(
                        onPressed: _openAiAssistant,
                        autonomousEmotes: true,
                        currentTab: currentTab,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        bottomNavigationBar: OwnerBottomNavBar(
          currentTab: currentTab,
          onTabSelected: _onTabSelected,
        ),
      ),
    );
  }
}
