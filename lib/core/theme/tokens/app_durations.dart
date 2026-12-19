import 'package:flutter/widgets.dart';

/// Motion tokens for the **PetConnect AI — Clinical Herbarium** design system.
///
/// Motion language: *"Tactile Paper & Living Pulse"* — calm, weighted, organic
/// arrival curves paired with crisp spring rebounds. Always honor
/// [prefersReducedMotion] before playing non-essential animations.
abstract final class AppDurations {
  const AppDurations._();

  // ── Duration scale ─────────────────────────────────────────────
  static const Duration short1 = Duration(milliseconds: 50);
  static const Duration short2 = Duration(milliseconds: 100);
  static const Duration short3 = Duration(milliseconds: 140);
  static const Duration short4 = Duration(milliseconds: 180);
  static const Duration medium1 = Duration(milliseconds: 240);
  static const Duration medium2 = Duration(milliseconds: 300);
  static const Duration medium3 = Duration(milliseconds: 360);
  static const Duration medium4 = Duration(milliseconds: 440);
  static const Duration long1 = Duration(milliseconds: 520);
  static const Duration long2 = Duration(milliseconds: 640);
  static const Duration shimmer = Duration(milliseconds: 1350);

  // ── Curves ─────────────────────────────────────────────────────
  static const Curve standard = Cubic(0.22, 1.0, 0.36, 1.0);
  static const Curve emphasizedDecelerate = Cubic(0.16, 1.0, 0.3, 1.0);
  static const Curve emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);
  static const Curve linear = Curves.linear;

  // ── Springs ────────────────────────────────────────────────────
  static const SpringDescription tactileSpring = SpringDescription(
    mass: 1.0,
    stiffness: 380.0,
    damping: 30.0,
  );

  static const SpringDescription sheetSpring = SpringDescription(
    mass: 1.0,
    stiffness: 280.0,
    damping: 28.0,
  );

  /// Capped stagger delay so lists never feel sluggish.
  static Duration staggerDelay(int index, {int stepMs = 45, int maxIndex = 6}) {
    final clamped = index.clamp(0, maxIndex);
    return Duration(milliseconds: clamped * stepMs);
  }

  /// Respects OS "reduce motion" / accessibility preferences.
  static bool prefersReducedMotion(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}
