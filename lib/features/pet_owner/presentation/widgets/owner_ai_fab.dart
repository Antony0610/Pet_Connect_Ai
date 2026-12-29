import 'package:flutter/material.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_bottom_nav_bar.dart';

export 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';

/// Floating 3D AI companion button shared by [OwnerScaffold].
///
/// Freestanding sculpted companion (no ring background, no corner switcher icon)
/// with soft grounded shadow, optional autonomous tab-flavored reactions, and
/// instant Hero morph to AI Chat.
class OwnerAiFab extends StatelessWidget {
  const OwnerAiFab({
    required this.onPressed,
    this.autonomousEmotes = false,
    this.currentTab,
    super.key,
  });

  final VoidCallback onPressed;
  final bool autonomousEmotes;
  final OwnerTab? currentTab;

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(MediaQuery.sizeOf(context).width);
    return AiMascotCompanion(
      size: isMobile ? 62 : 76,
      showSpeechBubble: true,
      showSwitcherBadge: false,
      enableHero: true,
      autonomousEmotes: autonomousEmotes,
      autonomousEmoteTab: currentTab,
      onTap: onPressed,
    );
  }
}
