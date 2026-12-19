import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/router/route_paths.dart';

/// Centralized navigation guard logic for GoRouter.
///
/// NOTE: This is client-side navigation protection for UX purposes ONLY.
/// Database security is strictly enforced at the PostgreSQL layer via RLS.
class RouteGuard {
  const RouteGuard(this._ref);

  final Ref _ref;

  /// Returns a path string to redirect to, or `null` to proceed.
  String? redirect(BuildContext context, GoRouterState state) {
    final location = state.uri.path;

    // Check current non-expired session from initialized Supabase client
    final client = _ref.read(supabaseClientProvider);
    final session = client.auth.currentSession;
    final isAuthenticated = session != null && !session.isExpired;

    final isSplash = location == RoutePaths.splash;
    final isOnboarding = location == RoutePaths.onboarding;
    final isAuthRoute =
        location == RoutePaths.login ||
        location == RoutePaths.register ||
        location == RoutePaths.forgotPassword ||
        location == RoutePaths.roleSelection ||
        location == RoutePaths.otpVerification ||
        location == RoutePaths.welcomeSuccess ||
        location == RoutePaths.initialPetSetup ||
        location.startsWith('/reset-password');

    final isPublicQrRoute =
        location.startsWith('/missing') ||
        location.startsWith('/emergency') ||
        location.startsWith('/adopt') ||
        location.startsWith('/verify');

    // Splash screen handles its own deferred navigation; public QR landings bypass guards
    if (isSplash || isPublicQrRoute) return null;

    // 1. Unauthenticated or expired session → redirect to Login
    if (!isAuthenticated) {
      if (isAuthRoute || isOnboarding) {
        return null;
      }
      return RoutePaths.login;
    }

    // Resolve authorized role from verified server profile when loaded;
    // fall back to selected portal during initial session hydration only.
    final profile = _ref.read(currentUserProfileProvider).valueOrNull;
    final activePortal =
        profile?.role ??
        _ref.read(selectedPortalProvider) ??
        AppPortal.petOwner;

    // 2. Authenticated user accessing auth/onboarding screens → redirect to portal home
    if (isAuthRoute || isOnboarding) {
      // Allow recovery screen while completing password reset
      if (location.startsWith('/reset-password')) {
        return null;
      }
      return portalHome(activePortal);
    }

    // 3. Enforce role-based cross-portal isolation (administrators may inspect portals)
    if (profile != null && !isPortalAuthorized(location, profile.role)) {
      return portalHome(profile.role);
    }

    return null;
  }

  /// Returns `true` if [role] is authorized to access [location].
  static bool isPortalAuthorized(String location, AppPortal role) {
    if (role == AppPortal.administrator) return true;

    if (location.startsWith('/admin')) {
      return false;
    }
    if (location.startsWith('/vet')) {
      return role == AppPortal.veterinarian;
    }
    if (location.startsWith('/rescue')) {
      return role == AppPortal.volunteerRescue;
    }
    return true;
  }

  /// Maps an [AppPortal] role to its canonical home route.
  static String portalHome(AppPortal portal) => switch (portal) {
    AppPortal.petOwner => RoutePaths.ownerHome,
    AppPortal.veterinarian => RoutePaths.vetHome,
    AppPortal.volunteerRescue => RoutePaths.rescueHome,
    AppPortal.administrator => RoutePaths.adminHome,
  };
}
