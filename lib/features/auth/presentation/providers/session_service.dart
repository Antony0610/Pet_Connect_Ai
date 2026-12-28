import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/services/secure_supabase_storage.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/usecase/usecase.dart';
import 'package:petconnect_ai/features/administrator/presentation/providers/admin_providers.dart';
import 'package:petconnect_ai/features/ai_services/presentation/providers/ai_providers.dart';
import 'package:petconnect_ai/features/auth/domain/entities/user_profile.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/sign_in_with_password.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/community_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/health_providers.dart'
    as health_p;
import 'package:petconnect_ai/features/pet_owner/presentation/providers/pet_providers.dart';
import 'package:petconnect_ai/features/realtime/presentation/providers/realtime_providers.dart';
import 'package:petconnect_ai/features/smart_collar/presentation/providers/smart_collar_providers.dart';
import 'package:petconnect_ai/features/storage/presentation/providers/storage_providers.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/providers/vet_providers.dart'
    as vet_p;
import 'package:petconnect_ai/features/volunteer_rescue/presentation/providers/rescue_providers.dart';
import 'package:petconnect_ai/router/route_guard.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Outcome returned by [SessionService.completeLogin] so `LoginScreen` only
/// needs to render feedback/navigation without owning async auth checks that
/// could be aborted if a route redirect unmounts the widget.
sealed class LoginOutcome {
  const LoginOutcome();
}

final class LoginSuccess extends LoginOutcome {
  const LoginSuccess({required this.targetPath, required this.profile});

  final String targetPath;
  final UserProfile profile;
}

final class LoginRejected extends LoginOutcome {
  const LoginRejected({required this.message, this.suggestedPortal});

  final String message;
  final AppPortal? suggestedPortal;
}

/// Centralized session lifecycle coordinator preventing logout→login hangs,
/// cross-role state leaks, stale Realtime channels, and widget-unmount races.
class SessionService {
  SessionService(this._ref);

  final Ref _ref;

  /// Clears all Supabase Realtime channels, guarantees local session removal
  /// even offline, and resets every user-scoped Riverpod provider.
  Future<void> signOutAndReset() async {
    _ref.read(authTransitionBusyProvider.notifier).state = true;
    try {
      final client = _ref.read(supabaseClientProvider);

      // 1. Remove every active Realtime channel first (bounded timeout).
      try {
        await client.removeAllChannels().timeout(const Duration(seconds: 2));
      } catch (_) {}

      // 2. Sign out (tries global with 3s cap, guarantees local wipe in finally).
      try {
        await _ref.read(signOutProvider)(const NoParams());
      } catch (_) {
        try {
          await client.auth.signOut(scope: SignOutScope.local);
        } catch (_) {}
      }

      // 3. Ensure encrypted local session token is removed.
      try {
        await SecureSupabaseLocalStorage().removePersistedSession();
      } catch (_) {}

      // 4. Reset all cached / keepAlive providers & transient UI state.
      resetSessionProviders();
    } finally {
      _ref.read(authTransitionBusyProvider.notifier).state = false;
    }
  }

  /// Invalidates user-scoped providers across all 4 portals and bumps
  /// [sessionEpochProvider] so `keepAlive` family caches drop immediately.
  void resetSessionProviders({AppPortal resetPortalTo = AppPortal.petOwner}) {
    _ref.read(sessionEpochProvider.notifier).state++;

    // Transient UI state
    _ref.read(selectedPetIdProvider.notifier).state = null;
    _ref.read(selectedPortalProvider.notifier).state = resetPortalTo;
    _ref.read(pendingVerificationEmailProvider.notifier).state = null;
    _ref.read(selectedCommunityCategoryProvider.notifier).state = 'All Topics';
    _ref.read(volunteerDutyStatusProvider.notifier).state = true;

    // Auth
    _ref.invalidate(currentUserProfileProvider);
    _ref.invalidate(splashDestinationProvider);

    // Pet Owner
    _ref.invalidate(petsProvider);
    _ref.invalidate(petDetailProvider);
    _ref.invalidate(petSettingsProvider);
    _ref.invalidate(activeLostAlertProvider);
    _ref.invalidate(communitySightingsProvider);
    _ref.invalidate(petSharesProvider);
    _ref.invalidate(communityEventsProvider);
    _ref.invalidate(communityPostsProvider);
    _ref.invalidate(health_p.healthRecordsProvider);
    _ref.invalidate(health_p.vaccinationsProvider);
    _ref.invalidate(health_p.healthTimelineEventsProvider);
    _ref.invalidate(health_p.petWeightLogsProvider);
    _ref.invalidate(health_p.treatmentPlansProvider);
    _ref.invalidate(health_p.petAppointmentsProvider);

    // Smart Collar
    _ref.invalidate(registeredCollarsProvider);
    _ref.invalidate(geofencesProvider);
    _ref.invalidate(collarLocationHistoryProvider);
    _ref.invalidate(collarActivitySummariesProvider);
    _ref.invalidate(liveGpsLocationStreamProvider);

    // Realtime
    _ref.invalidate(directMessagesProvider);
    _ref.invalidate(liveDirectMessagesStreamProvider);
    _ref.invalidate(userNotificationsProvider);
    _ref.invalidate(liveUserNotificationsStreamProvider);

    // AI & Storage
    _ref.invalidate(aiConversationsProvider);
    _ref.invalidate(aiChatMessagesProvider);
    _ref.invalidate(aiHealthScansProvider);
    _ref.invalidate(petGalleryMediaProvider);
    _ref.invalidate(petDocumentsProvider);

    // Veterinarian
    _ref.invalidate(vet_p.vetClinicsProvider);
    _ref.invalidate(vet_p.appointmentsProvider);
    _ref.invalidate(vet_p.patientQueueProvider);
    _ref.invalidate(vet_p.consultationProvider);
    _ref.invalidate(vet_p.prescriptionsProvider);
    _ref.invalidate(vet_p.pharmacyInventoryProvider);
    _ref.invalidate(vet_p.vetClinicAnalyticsProvider);
    _ref.invalidate(vet_p.treatmentPlansProvider);
    _ref.invalidate(vet_p.vetPatientsProvider);

    // Volunteer Rescue
    _ref.invalidate(activeLostPetAlertsProvider);
    _ref.invalidate(rescueMissionsProvider);
    _ref.invalidate(sightingsProvider);
    _ref.invalidate(allCommunitySightingsProvider);
    _ref.invalidate(rescueSheltersProvider);
    _ref.invalidate(volunteerRespondersProvider);

    // Administrator
    _ref.invalidate(adminAuditLogsProvider);
    _ref.invalidate(adminPlatformSettingsProvider);
    _ref.invalidate(adminUserDirectoryProvider);
    _ref.invalidate(adminStaffMembersProvider);
    _ref.invalidate(adminArticlesProvider);
    _ref.invalidate(adminDatabaseCountsProvider);
    _ref.invalidate(adminPlatformReportsProvider);
    _ref.invalidate(adminSecurityPostureProvider);
    _ref.invalidate(adminFlaggedContentProvider);
  }

  /// Runs password sign-in, server profile lookup, suspension check, and
  /// strict portal role enforcement **outside** widget state so route refreshes
  /// never unmount and abort verification halfway through.
  Future<LoginOutcome> completeLogin({
    required String email,
    required String password,
    required AppPortal selectedPortal,
  }) async {
    _ref.read(authTransitionBusyProvider.notifier).state = true;
    try {
      final signInResult = await _ref.read(signInWithPasswordProvider)(
        SignInParams(email: email, password: password),
      );

      final session = signInResult.fold((_) => null, (s) => s);
      if (session == null) {
        final msg = signInResult.fold(
          (f) => f.message,
          (_) => 'Unable to sign in. Please try again.',
        );
        return LoginRejected(message: msg);
      }

      // 1. Always fetch authoritative profile from Supabase (fail closed on error).
      final profileResult = await _ref.read(getUserProfileProvider)(
        session.userId,
      );
      final profile = profileResult.fold((_) => null, (p) => p);
      if (profile == null) {
        await _forceLocalClearOnly();
        final err = profileResult.fold(
          (f) => f.message,
          (_) => 'Account profile could not be loaded. Please try again.',
        );
        return LoginRejected(message: err);
      }

      // 2. Suspended account check.
      if (profile.isSuspended) {
        await _forceLocalClearOnly();
        return const LoginRejected(
          message:
              'Account suspended: Your account has been suspended by an administrator. Please contact support at support@petconnect.ai.',
        );
      }

      // 3. Administrator access check.
      if (selectedPortal == AppPortal.administrator &&
          profile.role != AppPortal.administrator) {
        await _forceLocalClearOnly();
        return const LoginRejected(
          message: 'Access denied: administrator account required.',
        );
      }

      // 4. Strict single-portal enforcement.
      if (profile.role != selectedPortal) {
        await _forceLocalClearOnly();
        final registeredName = switch (profile.role) {
          AppPortal.petOwner => 'Pet Owner',
          AppPortal.veterinarian => 'Veterinarian',
          AppPortal.volunteerRescue => 'Volunteer & Rescue',
          AppPortal.administrator => 'Administrator',
        };
        return LoginRejected(
          message:
              'This email is registered under the $registeredName Portal. Please sign in via the $registeredName Portal.',
          suggestedPortal: profile.role,
        );
      }

      // 5. Reset any prior user's cached state before entering the new portal.
      resetSessionProviders(resetPortalTo: profile.role);
      return LoginSuccess(
        targetPath: RouteGuard.portalHome(profile.role),
        profile: profile,
      );
    } finally {
      _ref.read(authTransitionBusyProvider.notifier).state = false;
    }
  }

  Future<void> _forceLocalClearOnly() async {
    final client = _ref.read(supabaseClientProvider);
    try {
      await client.removeAllChannels().timeout(const Duration(seconds: 2));
    } catch (_) {}
    try {
      await _ref.read(signOutProvider)(const NoParams());
    } catch (_) {
      try {
        await client.auth.signOut(scope: SignOutScope.local);
      } catch (_) {}
    }
    try {
      await SecureSupabaseLocalStorage().removePersistedSession();
    } catch (_) {}
    resetSessionProviders();
  }
}

final sessionServiceProvider = Provider<SessionService>(
  (ref) => SessionService(ref),
);
