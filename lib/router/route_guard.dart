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

  static bool _matchesSegment(String path, String prefix) =>
      path == prefix || path.startsWith('$prefix/');

  static bool _isPrivilegedRoute(String location) =>
      _matchesSegment(location, '/admin') ||
      _matchesSegment(location, '/vet') ||
      _matchesSegment(location, '/rescue');

  /// Returns a path string to redirect to, or `null` to proceed.
  String? redirect(BuildContext context, GoRouterState state) {
    final location = state.uri.path;

    // Check current non-expired session from initialized Supabase client
    final client = _ref.read(supabaseClientProvider);
    final session = client.auth.currentSession;
    final isAuthenticated = session != null && !session.isExpired;

    // Hold navigation steady while login verification or logout reset runs.
    if (_ref.read(authTransitionBusyProvider)) return null;

    final isSplash = location == RoutePaths.splash;
    final isOnboarding = location == RoutePaths.onboarding;
    final isPostSignupFlow =
        location == RoutePaths.welcomeSuccess ||
        location == RoutePaths.initialPetSetup;
    final isAuthRoute =
        location == RoutePaths.login ||
        location == RoutePaths.register ||
        location == RoutePaths.forgotPassword ||
        location == RoutePaths.roleSelection ||
        location == RoutePaths.otpVerification ||
        _matchesSegment(location, '/reset-password');

    // Segment-bounded public QR routes — explicitly excludes `/verify-otp`.
    final isPublicQrRoute =
        _matchesSegment(location, '/missing') ||
        _matchesSegment(location, '/emergency') ||
        _matchesSegment(location, '/passport') ||
        _matchesSegment(location, '/adopt') ||
        _matchesSegment(location, '/verify') ||
        location == '/verify.html';

    // Splash screen handles its own deferred navigation; public QR landings bypass guards.
    if (isSplash || isPublicQrRoute) return null;

    // 1. Unauthenticated or expired session → redirect to Login.
    if (!isAuthenticated) {
      if (isAuthRoute || isOnboarding || isPostSignupFlow) {
        return null;
      }
      return RoutePaths.login;
    }

    // Never trust stale `AsyncLoading.copyWithPrevious` data from a prior user.
    final profileAsync = _ref.read(currentUserProfileProvider);
    final rawProfile = (!profileAsync.isLoading && profileAsync.hasValue)
        ? profileAsync.value
        : null;
    final profile = (rawProfile != null && rawProfile.id == session.user.id)
        ? rawProfile
        : null;

    // 2. Allow post-signup onboarding and active password recovery to finish cleanly.
    final isRecoveryActive = _ref.read(authRecoveryActiveProvider);
    if (isPostSignupFlow ||
        _matchesSegment(location, '/reset-password') ||
        (isRecoveryActive && location == RoutePaths.forgotPassword)) {
      return null;
    }

    // 3. Authenticated user accessing auth/onboarding screens → portal home.
    if (isAuthRoute || isOnboarding) {
      if (profile != null) {
        return portalHome(profile.role);
      }
      return RoutePaths.splash;
    }

    // 4. Fail closed for privileged portals while profile is still loading or errored.
    if (profile == null) {
      if (_isPrivilegedRoute(location)) {
        return RoutePaths.splash;
      }
      return null;
    }

    // 5. Enforce role-based cross-portal isolation (administrators may inspect portals).
    if (!isPortalAuthorized(location, profile.role)) {
      return portalHome(profile.role);
    }

    return null;
  }

  /// Returns `true` if [role] is authorized to access [location].
  static bool isPortalAuthorized(String location, AppPortal role) {
    if (role == AppPortal.administrator) return true;

    if (_matchesSegment(location, '/admin')) {
      return false;
    }
    if (_matchesSegment(location, '/vet')) {
      return role == AppPortal.veterinarian;
    }
    if (_matchesSegment(location, '/rescue')) {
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
