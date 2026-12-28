import 'package:flutter/material.dart';
import 'package:petconnect_ai/core/theme/tokens/app_breakpoints.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';

export 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';

/// Floating 3D AI companion button shared by [OwnerScaffold].
///
/// Thin wrapper delegating all rendering, 3D tilt physics, speech bubble,
/// persistence, and switcher UI directly to [AiMascotCompanion].
class OwnerAiFab extends StatelessWidget {
  const OwnerAiFab({required this.onPressed, super.key});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final isMobile = AppBreakpoints.isMobile(MediaQuery.sizeOf(context).width);
    return AiMascotCompanion(
      size: isMobile ? 52 : 66,
      showSpeechBubble: true,
      showSwitcherBadge: true,
      enableHero: true,
      onTap: onPressed,
    );
  }
}
