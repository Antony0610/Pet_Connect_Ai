import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'package:petconnect_ai/core/theme/app_color_scheme.dart';
import 'package:petconnect_ai/core/theme/tokens/app_elevation.dart';
import 'package:petconnect_ai/core/theme/tokens/app_radius.dart';
import 'package:petconnect_ai/core/theme/tokens/app_spacing.dart';
import 'package:petconnect_ai/core/theme/tokens/app_typography.dart';

/// The **PetConnect AI Core** design-system theme.
///
/// Provides both Light and Dark [ThemeData] built from the centralized token
/// files. The Light theme is the authoritative master reference (frozen from
/// Stitch `DESIGN.md`); the Dark theme follows the established dark design
/// language and may be fine-tuned later.
///
/// Widgets consume theme properties via `Theme.of(context)` — never by
/// referencing raw token files directly.
abstract final class AppTheme {
  const AppTheme._();

  /// Light theme (master reference).
  static ThemeData get light => _buildTheme(
    colorScheme: AppColorScheme.light,
    brightness: Brightness.light,
  );

  /// Dark theme (tonal elevation, preserved accents).
  static ThemeData get dark => _buildTheme(
    colorScheme: AppColorScheme.dark,
    brightness: Brightness.dark,
  );

  /// Dynamic Light theme with custom accent color palette.
  static ThemeData lightWithAccent(Color primary, Color container) {
    final onPrimary =
        ThemeData.estimateBrightnessForColor(primary) == Brightness.dark
        ? const Color(0xFFFCFBF7)
        : const Color(0xFF111412);
    final onPrimaryContainer =
        ThemeData.estimateBrightnessForColor(container) == Brightness.dark
        ? const Color(0xFFFCFBF7)
        : const Color(0xFF111412);
    final customScheme = AppColorScheme.light.copyWith(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: container,
      onPrimaryContainer: onPrimaryContainer,
    );
    return _buildTheme(colorScheme: customScheme, brightness: Brightness.light);
  }

  /// Dynamic Dark theme with custom accent color palette preserving Obsidian Pine.
  static ThemeData darkWithAccent(Color primary, Color container) {
    final liftedPrimary =
        Color.lerp(primary, const Color(0xFFFCFBF7), 0.36) ?? primary;
    final darkContainer = Color.alphaBlend(
      primary.withValues(alpha: 0.28),
      AppColorScheme.dark.surfaceContainer,
    );
    final customScheme = AppColorScheme.dark.copyWith(
      primary: liftedPrimary,
      onPrimary: const Color(0xFF0A1410),
      primaryContainer: darkContainer,
      onPrimaryContainer:
          Color.lerp(primary, const Color(0xFFFCFBF7), 0.78) ??
          const Color(0xFFF2EFE8),
    );
    return _buildTheme(colorScheme: customScheme, brightness: Brightness.dark);
  }

  static ThemeData _buildTheme({
    required ColorScheme colorScheme,
    required Brightness brightness,
  }) {
    return ThemeData(
      // ── Core scheme ────────────────────────────────────────────
      colorScheme: colorScheme,
      brightness: brightness,
      useMaterial3: true,

      // ── Typography ─────────────────────────────────────────────
      textTheme: AppTypography.textTheme,
      primaryTextTheme: AppTypography.textTheme,

      // ── Elevation & surfaces ───────────────────────────────────
      scaffoldBackgroundColor: colorScheme.surface,
      applyElevationOverlayColor: false,

      // ── Component themes ───────────────────────────────────────
      // Card — crisp lifted architectural dossier card in both Light & Dark
      cardTheme: CardThemeData(
        elevation: 0,
        color: brightness == Brightness.dark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.brCard,
          side: BorderSide(color: colorScheme.outlineVariant, width: 1),
        ),
        margin: EdgeInsets.zero,
      ),

      // AppBar
      appBarTheme: AppBarTheme(
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
      ),

      // FloatingActionButton
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        elevation: AppElevation.level3,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.brCard),
      ),

      // Button
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          elevation: AppElevation.level1,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          textStyle: AppTypography.textTheme.labelLarge,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          textStyle: AppTypography.textTheme.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.md,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          side: BorderSide(color: colorScheme.outline),
          textStyle: AppTypography.textTheme.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.sm,
          ),
          shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
          textStyle: AppTypography.textTheme.labelLarge,
        ),
      ),

      // Input
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHighest,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.md,
        ),
        border: const OutlineInputBorder(
          borderRadius: AppRadius.brMd,
          borderSide: BorderSide.none,
        ),
        enabledBorder: const OutlineInputBorder(
          borderRadius: AppRadius.brMd,
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: AppRadius.brMd,
          borderSide: BorderSide(color: colorScheme.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: AppRadius.brMd,
          borderSide: BorderSide(color: colorScheme.error),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: AppRadius.brMd,
          borderSide: BorderSide(color: colorScheme.error, width: 2),
        ),
      ),

      // Chip
      chipTheme: ChipThemeData(
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brPill),
        side: BorderSide(color: colorScheme.outline),
        labelStyle: AppTypography.textTheme.labelMedium,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
      ),

      // Dialog
      dialogTheme: DialogThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.brSection,
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        backgroundColor: brightness == Brightness.dark
            ? colorScheme.surfaceContainer
            : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
      ),

      // Bottom Sheet
      bottomSheetTheme: BottomSheetThemeData(
        elevation: 0,
        modalElevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: AppRadius.brBottomSheet,
          side: BorderSide(color: colorScheme.outlineVariant),
        ),
        backgroundColor: brightness == Brightness.dark
            ? colorScheme.surfaceContainer
            : colorScheme.surfaceContainerLowest,
        surfaceTintColor: Colors.transparent,
      ),

      // Divider
      dividerTheme: DividerThemeData(
        color: colorScheme.outlineVariant,
        space: 1,
        thickness: 1,
      ),

      // List Tile
      listTileTheme: const ListTileThemeData(
        contentPadding: EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        shape: RoundedRectangleBorder(borderRadius: AppRadius.brMd),
      ),

      // Navigation Bar
      navigationBarTheme: NavigationBarThemeData(
        elevation: 0,
        height: 80,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        backgroundColor: brightness == Brightness.dark
            ? colorScheme.surfaceContainerLow
            : colorScheme.surface,
        indicatorColor: colorScheme.secondaryContainer,
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppTypography.textTheme.labelMedium?.copyWith(
              color: colorScheme.onSurface,
              fontWeight: AppTypography.semiBold,
            );
          }
          return AppTypography.textTheme.labelMedium?.copyWith(
            color: colorScheme.onSurfaceVariant,
          );
        }),
      ),

      // Snackbar (uses elevated surface + onSurface in dark mode so custom
      // dark backgrounds never inherit near-black onInverseSurface text)
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.brMd),
        backgroundColor: brightness == Brightness.dark
            ? colorScheme.surfaceContainerHighest
            : colorScheme.inverseSurface,
        contentTextStyle: AppTypography.textTheme.bodyMedium?.copyWith(
          color: brightness == Brightness.dark
              ? colorScheme.onSurface
              : colorScheme.onInverseSurface,
        ),
        actionTextColor: colorScheme.primary,
      ),

      // Tab Bar
      tabBarTheme: TabBarThemeData(
        labelColor: colorScheme.primary,
        unselectedLabelColor: colorScheme.onSurfaceVariant,
        indicatorColor: colorScheme.primary,
        dividerColor: colorScheme.outlineVariant.withValues(alpha: 0.45),
      ),

      // Switch
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.onPrimary;
          }
          return colorScheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.transparent;
          }
          return colorScheme.outline.withValues(alpha: 0.75);
        }),
      ),

      // Checkbox
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
      ),

      // Radio
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return colorScheme.primary;
          }
          return colorScheme.onSurfaceVariant;
        }),
      ),

      // Progress Indicator
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colorScheme.primary,
        linearTrackColor: colorScheme.surfaceContainerHighest,
        circularTrackColor: colorScheme.surfaceContainerHighest,
      ),

      // Tooltip
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colorScheme.inverseSurface,
          borderRadius: AppRadius.brMd,
        ),
        textStyle: AppTypography.textTheme.bodySmall?.copyWith(
          color: colorScheme.onInverseSurface,
        ),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
      ),

      // ── Page transitions ───────────────────────────────────────
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: <TargetPlatform, PageTransitionsBuilder>{
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        },
      ),
    );
  }
}
