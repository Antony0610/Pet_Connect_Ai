import 'package:flutter/material.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';

export 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';

/// Floating 3D AI companion button shared by [OwnerScaffold].
///
/// Freestanding sculpted companion (no ring background, no corner switcher icon)
/// with soft grounded shadow and instant Hero morph to AI Chat.
class OwnerAiFab extends StatelessWidget {
  const OwnerAiFab({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(MediaQuery.sizeOf(context).width);
    return AiMascotCompanion(
      size: isMobile ? 62 : 76,
      showSpeechBubble: true,
      showSwitcherBadge: false,
      enableHero: true,
      onTap: onPressed,
    );
  }
}
