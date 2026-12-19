import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Typography scale for the **PetConnect AI — Clinical Herbarium** design system.
///
/// Pairing (shared 1:1 with the web portal):
/// - Display / Headline: **Fraunces** (warm optical serif — high editorial recall)
/// - Title / Body / Label: **Plus Jakarta Sans** (clean humanist legibility)
/// - Clinical Telemetry / IDs / Counters: **JetBrains Mono** (`tabular-nums`)
abstract final class AppTypography {
  const AppTypography._();

  static const String displayFontFamily = 'Fraunces';
  static const String fontFamily = 'Plus Jakarta Sans';
  static const String monoFontFamily = 'JetBrains Mono';

  static const FontWeight regular = FontWeight.w400;
  static const FontWeight medium = FontWeight.w500;
  static const FontWeight semiBold = FontWeight.w600;
  static const FontWeight bold = FontWeight.w700;

  /// Complete geometry-only [TextTheme] pairing Fraunces display with Plus Jakarta Sans UI.
  static TextTheme get textTheme {
    final sans = GoogleFonts.plusJakartaSansTextTheme(_base);
    return sans.copyWith(
      displayLarge: GoogleFonts.fraunces(textStyle: _base.displayLarge),
      displayMedium: GoogleFonts.fraunces(textStyle: _base.displayMedium),
      displaySmall: GoogleFonts.fraunces(textStyle: _base.displaySmall),
      headlineLarge: GoogleFonts.fraunces(textStyle: _base.headlineLarge),
      headlineMedium: GoogleFonts.fraunces(textStyle: _base.headlineMedium),
      headlineSmall: GoogleFonts.fraunces(textStyle: _base.headlineSmall),
    );
  }

  /// Monospace clinical data style with tabular numerals for microchips,
  /// battery %, step counters, timestamps, and verification hashes.
  static TextStyle mono({
    double fontSize = 12,
    FontWeight fontWeight = semiBold,
    double letterSpacing = 0.4,
    Color? color,
    double? height,
  }) {
    return GoogleFonts.jetBrainsMono(
      fontSize: fontSize,
      fontWeight: fontWeight,
      letterSpacing: letterSpacing,
      color: color,
      height: height,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
  }

  /// Geometry base with tight editorial display tracking.
  static const TextTheme _base = TextTheme(
    displayLarge: TextStyle(
      fontSize: 52,
      height: 58 / 52,
      letterSpacing: -1.4,
      fontWeight: semiBold,
    ),
    displayMedium: TextStyle(
      fontSize: 42,
      height: 48 / 42,
      letterSpacing: -1.0,
      fontWeight: semiBold,
    ),
    displaySmall: TextStyle(
      fontSize: 34,
      height: 40 / 34,
      letterSpacing: -0.75,
      fontWeight: semiBold,
    ),
    headlineLarge: TextStyle(
      fontSize: 30,
      height: 36 / 30,
      letterSpacing: -0.6,
      fontWeight: semiBold,
    ),
    headlineMedium: TextStyle(
      fontSize: 26,
      height: 32 / 26,
      letterSpacing: -0.45,
      fontWeight: semiBold,
    ),
    headlineSmall: TextStyle(
      fontSize: 22,
      height: 28 / 22,
      letterSpacing: -0.3,
      fontWeight: semiBold,
    ),
    titleLarge: TextStyle(
      fontSize: 20,
      height: 26 / 20,
      letterSpacing: -0.2,
      fontWeight: semiBold,
    ),
    titleMedium: TextStyle(
      fontSize: 16,
      height: 22 / 16,
      letterSpacing: -0.1,
      fontWeight: semiBold,
    ),
    titleSmall: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0.0,
      fontWeight: semiBold,
    ),
    bodyLarge: TextStyle(
      fontSize: 16,
      height: 24 / 16,
      letterSpacing: 0.0,
      fontWeight: regular,
    ),
    bodyMedium: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0.1,
      fontWeight: regular,
    ),
    bodySmall: TextStyle(
      fontSize: 12,
      height: 17 / 12,
      letterSpacing: 0.15,
      fontWeight: regular,
    ),
    labelLarge: TextStyle(
      fontSize: 14,
      height: 20 / 14,
      letterSpacing: 0.1,
      fontWeight: semiBold,
    ),
    labelMedium: TextStyle(
      fontSize: 12,
      height: 16 / 12,
      letterSpacing: 0.25,
      fontWeight: medium,
    ),
    labelSmall: TextStyle(
      fontSize: 11,
      height: 15 / 11,
      letterSpacing: 0.35,
      fontWeight: medium,
    ),
  );
}
