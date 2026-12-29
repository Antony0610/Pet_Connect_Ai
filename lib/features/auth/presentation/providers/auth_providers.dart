import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/usecase/usecase.dart';
import 'package:petconnect_ai/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:petconnect_ai/features/auth/data/datasources/onboarding_local_datasource.dart';
import 'package:petconnect_ai/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:petconnect_ai/features/auth/data/repositories/onboarding_repository_impl.dart';
import 'package:petconnect_ai/features/auth/domain/entities/user_profile.dart';
import 'package:petconnect_ai/features/auth/domain/repositories/auth_repository.dart';
import 'package:petconnect_ai/features/auth/domain/repositories/onboarding_repository.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/complete_onboarding.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/create_account.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/get_current_session.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/get_user_profile.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/is_onboarding_complete.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/resend_email_otp.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/reset_password_for_email.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/sign_in_with_password.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/sign_out.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/update_password.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/upsert_user_profile.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/verify_email_otp.dart';
import 'package:petconnect_ai/features/auth/domain/usecases/verify_recovery_otp.dart';
import 'package:petconnect_ai/router/route_paths.dart';

// ──────────────────────────────────────────────────────────────────
// Data sources
// ──────────────────────────────────────────────────────────────────

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>(
  (ref) => AuthRemoteDataSourceImpl(ref.watch(supabaseClientProvider)),
);

final onboardingLocalDataSourceProvider = Provider<OnboardingLocalDataSource>(
  (ref) => OnboardingLocalDataSourceImpl(ref.watch(sharedPreferencesProvider)),
);

// ──────────────────────────────────────────────────────────────────
// Repositories
// ──────────────────────────────────────────────────────────────────

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepositoryImpl(ref.watch(authRemoteDataSourceProvider)),
);

final onboardingRepositoryProvider = Provider<OnboardingRepository>(
  (ref) =>
      OnboardingRepositoryImpl(ref.watch(onboardingLocalDataSourceProvider)),
);

// ──────────────────────────────────────────────────────────────────
// Use cases
// ──────────────────────────────────────────────────────────────────

final getCurrentSessionProvider = Provider<GetCurrentSession>(
  (ref) => GetCurrentSession(ref.watch(authRepositoryProvider)),
);

final isOnboardingCompleteProvider = Provider<IsOnboardingComplete>(
  (ref) => IsOnboardingComplete(ref.watch(onboardingRepositoryProvider)),
);

final completeOnboardingProvider = Provider<CompleteOnboarding>(
  (ref) => CompleteOnboarding(ref.watch(onboardingRepositoryProvider)),
);

final signInWithPasswordProvider = Provider<SignInWithPassword>(
  (ref) => SignInWithPassword(ref.watch(authRepositoryProvider)),
);

final createAccountProvider = Provider<CreateAccount>(
  (ref) => CreateAccount(ref.watch(authRepositoryProvider)),
);

final verifyEmailOtpProvider = Provider<VerifyEmailOtp>(
  (ref) => VerifyEmailOtp(ref.watch(authRepositoryProvider)),
);

final resendEmailOtpProvider = Provider<ResendEmailOtp>(
  (ref) => ResendEmailOtp(ref.watch(authRepositoryProvider)),
);

final signOutProvider = Provider<SignOut>(
  (ref) => SignOut(ref.watch(authRepositoryProvider)),
);

final resetPasswordForEmailProvider = Provider<ResetPasswordForEmail>(
  (ref) => ResetPasswordForEmail(ref.watch(authRepositoryProvider)),
);

final verifyRecoveryOtpProvider = Provider<VerifyRecoveryOtp>(
  (ref) => VerifyRecoveryOtp(ref.watch(authRepositoryProvider)),
);

final updatePasswordProvider = Provider<UpdatePassword>(
  (ref) => UpdatePassword(ref.watch(authRepositoryProvider)),
);

/// True while a password-recovery OTP or deep-link session is setting a new
/// password, keeping `RouteGuard` from bouncing straight into a portal home.
final authRecoveryActiveProvider = StateProvider<bool>((ref) => false);

final getUserProfileProvider = Provider<GetUserProfile>(
  (ref) => GetUserProfile(ref.watch(authRepositoryProvider)),
);

final upsertUserProfileProvider = Provider<UpsertUserProfile>(
  (ref) => UpsertUserProfile(ref.watch(authRepositoryProvider)),
);

/// Transient signup state: pending verification email.
final pendingVerificationEmailProvider = StateProvider<String?>((ref) => null);

/// Transient signup state: selected role portal on Role Selection screen.
final selectedPortalProvider = StateProvider<AppPortal>(
  (ref) => AppPortal.petOwner,
);

/// Asynchronously resolves the currently authenticated user's profile.
///
/// Keyed strictly on [currentUserIdProvider] + [sessionEpochProvider] so token
/// refreshes never trigger redundant reloads. Server DB fields take precedence
/// over cached preferences, and fetch failures surface as errors instead of
/// silently demoting privileged accounts to [AppPortal.petOwner].
final currentUserProfileProvider = FutureProvider<UserProfile?>((ref) async {
  ref.watch(sessionEpochProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) return null;

  final client = ref.watch(supabaseClientProvider);
  final user = client.auth.currentUser;
  if (user == null || user.id != userId) return null;

  final prefs = ref.watch(sharedPreferencesProvider);
  final cachedName = prefs.getString('user_profile_name_$userId');
  final cachedPhone = prefs.getString('user_profile_phone_$userId');
  final cachedCity = prefs.getString('user_profile_city_$userId');
  final cachedBio = prefs.getString('user_profile_bio_$userId');
  final cachedAvatar = prefs.getString('user_profile_avatar_$userId');

  final getUserProfile = ref.watch(getUserProfileProvider);
  final profileResult = await getUserProfile(userId);
  return profileResult.fold(
    (failure) => throw Exception(failure.message),
    (profile) {
      if (profile == null) return null;
      // Authoritative DB values win; fall back to local cache only when empty.
      return profile.copyWith(
        fullName: profile.fullName.trim().isNotEmpty
            ? profile.fullName
            : (cachedName ?? profile.fullName),
        phone: (profile.phone != null && profile.phone!.trim().isNotEmpty)
            ? profile.phone
            : cachedPhone,
        city: (profile.city != null && profile.city!.trim().isNotEmpty)
            ? profile.city
            : cachedCity,
        bio: (profile.bio != null && profile.bio!.trim().isNotEmpty)
            ? profile.bio
            : cachedBio,
        avatarUrl:
            (profile.avatarUrl != null && profile.avatarUrl!.trim().isNotEmpty)
            ? profile.avatarUrl
            : cachedAvatar,
      );
    },
  );
});

/// Resolves the Splash screen's destination.
///
/// Auto-disposed and keyed to [currentUserIdProvider] + [sessionEpochProvider]
/// so signing out or switching roles can never loop back to a stale cached
/// `'/login'` or `'/vet'` destination.
final splashDestinationProvider = FutureProvider.autoDispose<String>((
  ref,
) async {
  ref.watch(sessionEpochProvider);
  ref.watch(currentUserIdProvider);

  final getCurrentSession = ref.watch(getCurrentSessionProvider);
  final isOnboardingComplete = ref.watch(isOnboardingCompleteProvider);

  final sessionResult = await getCurrentSession(const NoParams());
  final session = sessionResult.fold((_) => null, (session) => session);

  // Authenticated → route strictly from verified server profile role.
  if (session != null) {
    final getUserProfile = ref.watch(getUserProfileProvider);
    final profileResult = await getUserProfile(session.userId);
    final profile = profileResult.fold(
      (failure) => throw Exception(failure.message),
      (p) => p,
    );
    if (profile == null) {
      throw Exception('Unable to load your account profile. Please retry.');
    }
    if (profile.isSuspended) {
      throw Exception('This account has been suspended by an administrator.');
    }

    return switch (profile.role) {
      AppPortal.petOwner => RoutePaths.ownerHome,
      AppPortal.veterinarian => RoutePaths.vetHome,
      AppPortal.volunteerRescue => RoutePaths.rescueHome,
      AppPortal.administrator => RoutePaths.adminHome,
    };
  }

  // Unauthenticated → onboarding or login.
  final onboardingResult = await isOnboardingComplete(const NoParams());
  final hasSeenOnboarding = onboardingResult.fold(
    (_) => false,
    (complete) => complete,
  );

  return hasSeenOnboarding ? RoutePaths.login : RoutePaths.onboarding;
});
