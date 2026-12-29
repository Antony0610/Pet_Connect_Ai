import 'package:flutter/material.dart';

/// Raw color tokens for the **PetConnect AI — Clinical Herbarium** design system.
///
/// Replaces generic Material 3 lavender/purple defaults with an editorial
/// veterinary palette shared 1:1 with the web portal (`tokens.css`):
/// - Light ("Warm Bone"): unbleached warm paper `#F6F3EC` + espresso ink `#171916`
/// - Dark ("Obsidian Pine"): deep warm forest `#0E1210` + warm chalk `#F2EFE8`
/// - Primary Anchor: Deep Botanical Pine `#0F4C3A`
/// - Semantic Alerts / Lost Mode: Signal Terracotta `#C2512D`
/// - Verified Seals / Immunizations: Burnished Brass `#9A6F22`
///
/// Consume through [ColorScheme] / [ThemeData] / [Theme.of(context)].
abstract final class AppColors {
  const AppColors._();

  // ───────────────────────────────────────────────────────────────
  // Seed (shared brand anchor — Deep Botanical Pine)
  // ───────────────────────────────────────────────────────────────
  static const Color seed = Color(0xFF0F4C3A);

  // ═══════════════════════════════════════════════════════════════
  // LIGHT — "Warm Bone" (master reference)
  // ═══════════════════════════════════════════════════════════════
  static const Color lightPrimary = Color(0xFF0F4C3A);
  static const Color lightOnPrimary = Color(0xFFFCFBF7);
  static const Color lightPrimaryContainer = Color(0xFFDCEBE4);
  static const Color lightOnPrimaryContainer = Color(0xFF082E22);

  static const Color lightSecondary = Color(0xFF4F5D54);
  static const Color lightOnSecondary = Color(0xFFFCFBF7);
  static const Color lightSecondaryContainer = Color(0xFFE6ECE7);
  static const Color lightOnSecondaryContainer = Color(0xFF212B25);

  static const Color lightTertiary = Color(0xFF9A6F22); // Burnished Brass
  static const Color lightOnTertiary = Color(0xFFFCFBF7);
  static const Color lightTertiaryContainer = Color(0xFFF3E7C9);
  static const Color lightOnTertiaryContainer = Color(0xFF4A3308);

  static const Color lightError = Color(0xFFC2512D); // Signal Terracotta
  static const Color lightOnError = Color(0xFFFFFFFF);
  static const Color lightErrorContainer = Color(0xFFF9E2DA);
  static const Color lightOnErrorContainer = Color(0xFF6B220B);

  static const Color lightBackground = Color(0xFFF6F3EC);
  static const Color lightOnBackground = Color(0xFF171916);

  static const Color lightSurface = Color(0xFFF6F3EC);
  static const Color lightOnSurface = Color(0xFF171916);
  static const Color lightSurfaceVariant = Color(0xFFEDE8DC);
  static const Color lightOnSurfaceVariant = Color(0xFF5B6158);

  static const Color lightSurfaceDim = Color(0xFFE6E0D3);
  static const Color lightSurfaceBright = Color(0xFFFCFBF7);
  static const Color lightSurfaceContainerLowest = Color(0xFFFCFBF7);
  static const Color lightSurfaceContainerLow = Color(0xFFF3EFE6);
  static const Color lightSurfaceContainer = Color(0xFFEDE8DC);
  static const Color lightSurfaceContainerHigh = Color(0xFFE6E0D3);
  static const Color lightSurfaceContainerHighest = Color(0xFFDED7C8);

  static const Color lightOutline = Color(0xFF7A8076);
  static const Color lightOutlineVariant = Color(0xFFD5CFC0);
  static const Color lightSurfaceTint = Color(0xFF0F4C3A);
  static const Color lightInverseSurface = Color(0xFF1E2420);
  static const Color lightInverseOnSurface = Color(0xFFF2EFE8);
  static const Color lightInversePrimary = Color(0xFF5CC4A0);

  // Fixed accent roles
  static const Color primaryFixed = Color(0xFFDCEBE4);
  static const Color primaryFixedDim = Color(0xFF9AD4BC);
  static const Color onPrimaryFixed = Color(0xFF06251C);
  static const Color onPrimaryFixedVariant = Color(0xFF0F4C3A);
  static const Color secondaryFixed = Color(0xFFE6ECE7);
  static const Color secondaryFixedDim = Color(0xFFBEC8C1);
  static const Color onSecondaryFixed = Color(0xFF1A221D);
  static const Color onSecondaryFixedVariant = Color(0xFF3E4A42);
  static const Color tertiaryFixed = Color(0xFFF3E7C9);
  static const Color tertiaryFixedDim = Color(0xFFE0BA68);
  static const Color onTertiaryFixed = Color(0xFF332204);
  static const Color onTertiaryFixedVariant = Color(0xFF705014);

  // ═══════════════════════════════════════════════════════════════
  // DARK — "Obsidian Pine" (warm forest obsidian, never pure black)
  // ═══════════════════════════════════════════════════════════════
  static const Color darkPrimary = Color(0xFF5CC4A0);
  static const Color darkOnPrimary = Color(0xFF072B20);
  static const Color darkPrimaryContainer = Color(0xFF132B23);
  static const Color darkOnPrimaryContainer = Color(0xFFBDE8D8);

  static const Color darkSecondary = Color(0xFFB5C4B9);
  static const Color darkOnSecondary = Color(0xFF202A23);
  static const Color darkSecondaryContainer = Color(0xFF28332C);
  static const Color darkOnSecondaryContainer = Color(0xFFDDE7E0);

  static const Color darkTertiary = Color(0xFFE0BA68); // Luminous Brass
  static const Color darkOnTertiary = Color(0xFF3A2806);
  static const Color darkTertiaryContainer = Color(0xFF3B2D10);
  static const Color darkOnTertiaryContainer = Color(0xFFF6E6BC);

  static const Color darkError = Color(0xFFF08A65); // Warm Terracotta
  static const Color darkOnError = Color(0xFF4F1705);
  static const Color darkErrorContainer = Color(0xFF451E13);
  static const Color darkOnErrorContainer = Color(0xFFFBD8CC);

  static const Color darkBackground = Color(0xFF0E1210);
  static const Color darkOnBackground = Color(0xFFF2EFE8);

  static const Color darkSurface = Color(0xFF0E1210);
  static const Color darkOnSurface = Color(0xFFF2EFE8);
  static const Color darkSurfaceVariant = Color(0xFF232B27);
  static const Color darkOnSurfaceVariant = Color(0xFF9BA398);

  static const Color darkSurfaceDim = Color(0xFF0A0D0B);
  static const Color darkSurfaceBright = Color(0xFF333F39);
  static const Color darkSurfaceContainerLowest = Color(0xFF0A0D0B);
  static const Color darkSurfaceContainerLow = Color(0xFF161D19);
  static const Color darkSurfaceContainer = Color(0xFF1C2420);
  static const Color darkSurfaceContainerHigh = Color(0xFF242E29);
  static const Color darkSurfaceContainerHighest = Color(0xFF2E3A34);

  static const Color darkOutline = Color(0xFF748076);
  // Warm translucent chalk hairline stays crisp over every elevated dark tier.
  static const Color darkOutlineVariant = Color(0x26F2EFE8);
  static const Color darkSurfaceTint = Color(0xFF5CC4A0);
  static const Color darkInverseSurface = Color(0xFFF2EFE8);
  static const Color darkInverseOnSurface = Color(0xFF171916);
  static const Color darkInversePrimary = Color(0xFF0F4C3A);

  // ═══════════════════════════════════════════════════════════════
  // Neutral primitives & functional overlays
  // ═══════════════════════════════════════════════════════════════
  static const Color white = Color(0xFFFCFBF7);
  static const Color black = Color(0xFF0E1210);
  static const Color transparent = Color(0x00000000);

  /// Architectural hairline borders
  static const Color cardBorderLight = Color(0x1A171916);
  static const Color cardBorderDark = Color(0x1AF2EFE8);

  /// Dividers
  static const Color dividerLight = Color(0x17171916);
  static const Color dividerDark = Color(0x17F2EFE8);

  /// Interactive/focus overlay
  static Color focusOverlayLight = lightPrimary.withValues(alpha: 0.10);
  static Color focusOverlayDark = darkPrimary.withValues(alpha: 0.12);

  /// Translucent frosted-paper bar surface
  static Color glassLight = lightSurface.withValues(alpha: 0.78);
  static Color glassDark = darkSurface.withValues(alpha: 0.78);

  // ═══════════════════════════════════════════════════════════════
  // Portal identity accents (distinct editorial pigments)
  // ═══════════════════════════════════════════════════════════════
  static const Color petOwnerAccent = Color(0xFF0F4C3A); // Botanical Pine
  static const Color veterinarianAccent = Color(0xFF1E4E79); // Clinical Slate Blue
  static const Color volunteerRescueAccent = Color(0xFFC2512D); // Signal Terracotta
  static const Color administratorAccent = Color(0xFF3F424E); // Graphite Iron

  static const Color petOwnerAccentContainerLight = Color(0xFFDCEBE4);
  static const Color petOwnerAccentContainerDark = Color(0xFF132B23);
  static const Color petOwnerOnAccentContainerDark = Color(0xFF9AD4BC);

  // ═══════════════════════════════════════════════════════════════
  // Semantic status colors (harmonized earthy tones)
  // ═══════════════════════════════════════════════════════════════
  static const Color success = Color(0xFF1B5E3F);
  static const Color onSuccess = Color(0xFFFFFFFF);
  static const Color successContainer = Color(0xFFD3ECDD);
  static const Color warning = Color(0xFF9A6F22);
  static const Color onWarning = Color(0xFFFFFFFF);
  static const Color warningContainer = Color(0xFFF3E7C9);
  static const Color info = Color(0xFF1E4E79);
  static const Color infoContainer = Color(0xFFD8E6F2);
}
