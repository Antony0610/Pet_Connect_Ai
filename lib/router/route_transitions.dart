import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';

/// Shared Clinical Herbarium page transitions that stay calm, lightweight on
/// low-core devices, and honor the OS reduced-motion preference.
CustomTransitionPage<T> editorialFadePage<T>({
  required LocalKey key,
  required Widget child,
  String? name,
  Duration duration = AppDurations.short4,
}) {
  return CustomTransitionPage<T>(
    key: key,
    name: name,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: AppDurations.short3,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (AppDurations.prefersReducedMotion(context)) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppDurations.standard,
        reverseCurve: AppDurations.emphasizedAccelerate,
      );
      return FadeTransition(
        opacity: curved,
        child: child,
      );
    },
  );
}

/// Subtle horizontal drift + fade for pushed detail routes (calmer and faster
/// on Android than a full-width iOS slide).
CustomTransitionPage<T> editorialSlideFadePage<T>({
  required LocalKey key,
  required Widget child,
  String? name,
  Duration duration = const Duration(milliseconds: 200),
}) {
  return CustomTransitionPage<T>(
    key: key,
    name: name,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: AppDurations.short3,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (AppDurations.prefersReducedMotion(context)) {
        return child;
      }
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppDurations.emphasizedDecelerate,
        reverseCurve: AppDurations.emphasizedAccelerate,
      );
      return FadeTransition(
        opacity: curved,
        child: SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(0.055, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        ),
      );
    },
  );
}
