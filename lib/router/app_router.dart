import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/core/theme/tokens/app_durations.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_audit_logs_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_community_moderation_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_content_management_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_platform_health_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_platform_reports_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_platform_settings_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_security_center_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_staff_management_screen.dart';
import 'package:petconnect_ai/features/administrator/presentation/screens/admin_user_management_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/create_account_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/initial_pet_setup_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/login_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/onboarding_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/otp_verification_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/role_selection_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/splash_screen.dart';
import 'package:petconnect_ai/features/auth/presentation/screens/welcome_success_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/activate_lost_mode_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/add_pet_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_assistant_chat_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_diagnostic_center_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_health_analysis_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_health_insights_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_history_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_hub_dashboard_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_recommendations_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_reports_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ai_scan_identify_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/community_achievements_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/community_events_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/community_hub_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/community_messages_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/community_search_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/community_settings_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/community_sightings_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/create_post_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/delete_pet_confirmation_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/discover_feed_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/edit_pet_profile_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/global_search_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/growth_weight_analytics_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/health_passport_dashboard_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/health_passport_timeline_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/home_dashboard_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/ingredient_plant_toxicity_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/live_activity_feed_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/local_community_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/lost_found_community_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/lost_pet_dashboard_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/medical_history_record_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/my_pets_list_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/notifications_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/pet_adoption_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/pet_documents_vault_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/pet_media_gallery_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/pet_profile_detail_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/pet_settings_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/pet_sharing_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/profile_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/saved_content_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/settings_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/smart_collar_activity_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/smart_collar_dashboard_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/smart_collar_diagnostics_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/smart_collar_geofence_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/smart_collar_settings_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/smart_collar_tracking_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/treatment_plan_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/vaccination_overview_screen.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_portal_shell.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/appointment_management_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/clinic_analytics_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/clinic_management_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/consultation_workspace_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/digital_prescription_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/inventory_pharmacy_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/patient_medical_record_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/patient_queue_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/patient_registry_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/todays_appointments_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/treatment_plan_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/vet_dashboard_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/vet_profile_screen.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/screens/vet_settings_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/active_rescue_operations_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/emergency_operations_center_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/mission_accepted_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/mission_completed_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/mission_dashboard_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/mission_details_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/nearby_rescue_requests_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/pet_sharing_permissions_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/rescue_community_reports_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/rescue_history_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/volunteer_achievements_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/volunteer_assistance_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/volunteer_network_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/volunteer_profile_screen.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/screens/volunteer_settings_screen.dart';
import 'package:petconnect_ai/router/route_guard.dart';
import 'package:petconnect_ai/router/route_observer.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:petconnect_ai/router/route_transitions.dart';
import 'package:petconnect_ai/shared/widgets/screens/public_qr_landing_screen.dart';

/// The app's [GoRouter], exposed via Riverpod.
///
/// Declares the complete navigation graph for all four portals. Feature screens
/// replace any legacy placeholder stubs while paths, names, and structure stay
/// stable.
///
/// Auth redirect logic lives in [RouteGuard] (currently permissive — no
/// gating until the Auth feature phase wires real session state).
final routerProvider = Provider<GoRouter>((ref) {
  final logger = ref.watch(loggerProvider);
  final guard = RouteGuard(ref);
  final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

  final refreshNotifier = _AuthRouterRefreshNotifier(ref);
  ref.onDispose(refreshNotifier.dispose);

  final router = GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: RoutePaths.splash,
    debugLogDiagnostics: ref.watch(appConfigProvider).isDebuggable,
    observers: [AppRouteObserver(logger)],
    refreshListenable: refreshNotifier,
    redirect: guard.redirect,
    errorBuilder: (context, state) => Scaffold(
      appBar: AppBar(title: const Text('Page Not Found')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.explore_off_outlined, size: 48),
              const SizedBox(height: 12),
              Text(
                'We could not find "${state.uri.path}".',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => context.go(RoutePaths.ownerHome),
                child: const Text('Go to Home'),
              ),
            ],
          ),
        ),
      ),
    ),
    routes: [
      // ── Root / shared ──────────────────────────────────────────
      GoRoute(
        path: RoutePaths.splash,
        name: RouteNames.splash,
        pageBuilder: (context, state) => editorialFadePage(
          key: state.pageKey,
          name: state.name,
          child: const SplashScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.onboarding,
        name: RouteNames.onboarding,
        pageBuilder: (context, state) => editorialFadePage(
          key: state.pageKey,
          name: state.name,
          child: const OnboardingScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.globalSearch,
        name: RouteNames.globalSearch,
        builder: (context, state) => const GlobalSearchScreen(),
      ),

      // ── Public QR Landing Destinations ────────────────────────────
      GoRoute(
        path: RoutePaths.publicMissing,
        name: RouteNames.publicMissing,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'missing',
          id: state.pathParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicMissingQuery,
        name: RouteNames.publicMissingQuery,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'missing',
          id:
              state.uri.queryParameters['id'] ??
              state.uri.queryParameters['alert_id'] ??
              '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicEmergency,
        name: RouteNames.publicEmergency,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'emergency',
          id: state.pathParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicEmergencyQuery,
        name: RouteNames.publicEmergencyQuery,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'emergency',
          id: state.uri.queryParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicPassport,
        name: RouteNames.publicPassport,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'emergency',
          id: state.pathParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicPassportQuery,
        name: RouteNames.publicPassportQuery,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'emergency',
          id: state.uri.queryParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicAdopt,
        name: RouteNames.publicAdopt,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'adopt',
          id: state.pathParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicAdoptQuery,
        name: RouteNames.publicAdoptQuery,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'adopt',
          id: state.uri.queryParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicVerifyVaccine,
        name: RouteNames.publicVerifyVaccine,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'verify',
          id: state.pathParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicVerify,
        name: RouteNames.publicVerify,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'verify',
          id: state.pathParameters['id'] ?? '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicVerifyQuery,
        name: RouteNames.publicVerifyQuery,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'verify',
          id:
              state.uri.queryParameters['id'] ??
              state.uri.queryParameters['vax_id'] ??
              '',
          queryParams: state.uri.queryParameters,
        ),
      ),
      GoRoute(
        path: RoutePaths.publicVerifyHtml,
        name: RouteNames.publicVerifyHtml,
        builder: (context, state) => PublicQrLandingScreen(
          type: 'verify',
          id:
              state.uri.queryParameters['id'] ??
              state.uri.queryParameters['vax_id'] ??
              '',
          queryParams: state.uri.queryParameters,
        ),
      ),

      // ── Auth ───────────────────────────────────────────────────
      GoRoute(
        path: RoutePaths.login,
        name: RouteNames.login,
        pageBuilder: (context, state) => editorialFadePage(
          key: state.pageKey,
          name: state.name,
          child: const LoginScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.register,
        name: RouteNames.register,
        pageBuilder: (context, state) => editorialSlideFadePage(
          key: state.pageKey,
          name: state.name,
          child: const CreateAccountScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.forgotPassword,
        name: RouteNames.forgotPassword,
        pageBuilder: (context, state) => editorialSlideFadePage(
          key: state.pageKey,
          name: state.name,
          child: const ForgotPasswordScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.resetPassword,
        name: RouteNames.resetPassword,
        pageBuilder: (context, state) => editorialSlideFadePage(
          key: state.pageKey,
          name: state.name,
          child: const ForgotPasswordScreen(startAtNewPassword: true),
        ),
      ),
      GoRoute(
        path: RoutePaths.roleSelection,
        name: RouteNames.roleSelection,
        pageBuilder: (context, state) => editorialFadePage(
          key: state.pageKey,
          name: state.name,
          child: const RoleSelectionScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.otpVerification,
        name: RouteNames.otpVerification,
        pageBuilder: (context, state) => editorialSlideFadePage(
          key: state.pageKey,
          name: state.name,
          child: const OtpVerificationScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.welcomeSuccess,
        name: RouteNames.welcomeSuccess,
        pageBuilder: (context, state) => editorialFadePage(
          key: state.pageKey,
          name: state.name,
          child: const WelcomeSuccessScreen(),
        ),
      ),
      GoRoute(
        path: RoutePaths.initialPetSetup,
        name: RouteNames.initialPetSetup,
        pageBuilder: (context, state) => editorialSlideFadePage(
          key: state.pageKey,
          name: state.name,
          child: const InitialPetSetupScreen(),
        ),
      ),

      // ── Pet Owner portal (persistent 5-tab shell) ──────────────
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) =>
            OwnerPortalShell(navigationShell: navigationShell),
        branches: [
          // Branch 0 — Home (+ owner-level pushed routes on root navigator)
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.ownerHome,
                name: RouteNames.ownerHome,
                builder: (context, state) => const HomeDashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'notifications',
                    name: RouteNames.ownerNotifications,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const NotificationsScreen(),
                  ),
                  GoRoute(
                    path: 'health',
                    name: RouteNames.ownerHealth,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const HealthPassportDashboardScreen(),
                    routes: [
                      GoRoute(
                        path: 'medical',
                        name: RouteNames.ownerHealthMedical,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const MedicalHistoryRecordScreen(),
                      ),
                      GoRoute(
                        path: 'vaccinations',
                        name: RouteNames.ownerHealthVaccinations,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const VaccinationOverviewScreen(),
                      ),
                      GoRoute(
                        path: 'timeline',
                        name: RouteNames.ownerHealthTimeline,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const HealthPassportTimelineScreen(),
                      ),
                      GoRoute(
                        path: 'growth',
                        name: RouteNames.ownerHealthGrowth,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const GrowthWeightAnalyticsScreen(),
                      ),
                      GoRoute(
                        path: 'vault',
                        name: RouteNames.ownerHealthVault,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const PetDocumentsVaultScreen(),
                      ),
                      GoRoute(
                        path: 'treatment',
                        name: RouteNames.ownerHealthTreatment,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const TreatmentPlanScreen(),
                      ),
                    ],
                  ),
                  // Direct sibling so /owner/ai/chat NEVER injects a phantom
                  // AiHub route between Home and AI Chat (real Hero morph!).
                  GoRoute(
                    path: 'ai/chat',
                    name: RouteNames.ownerAiChat,
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) {
                      final convId =
                          state.uri.queryParameters['conversationId'];
                      final prompt =
                          state.uri.queryParameters['prompt'] ??
                          state.uri.queryParameters['q'];
                      final fromHub =
                          state.uri.queryParameters['from'] == 'hub';
                      return editorialFadePage(
                        key: state.pageKey,
                        name: state.name,
                        duration: AppDurations.medium2,
                        child: AiAssistantChatScreen(
                          initialConversationId: convId,
                          initialPrompt: prompt,
                          openedFromHub: fromHub,
                        ),
                      );
                    },
                  ),
                  GoRoute(
                    path: 'ai',
                    name: RouteNames.ownerAiAssistant,
                    parentNavigatorKey: rootNavigatorKey,
                    pageBuilder: (context, state) => editorialFadePage(
                      key: state.pageKey,
                      name: state.name,
                      duration: AppDurations.medium2,
                      child: const AiHubDashboardScreen(),
                    ),
                    routes: [
                      GoRoute(
                        path: 'insights',
                        name: RouteNames.ownerAiInsights,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const AiHealthInsightsScreen(),
                      ),
                      GoRoute(
                        path: 'recommendations',
                        name: RouteNames.ownerAiRecommendations,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const AiRecommendationsScreen(),
                      ),
                      GoRoute(
                        path: 'reports',
                        name: RouteNames.ownerAiReports,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => const AiReportsScreen(),
                      ),
                      GoRoute(
                        path: 'history',
                        name: RouteNames.ownerAiHistory,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => const AiHistoryScreen(),
                      ),
                      GoRoute(
                        path: 'analysis',
                        name: RouteNames.ownerAiAnalysis,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const AiHealthAnalysisScreen(),
                      ),
                      GoRoute(
                        path: 'diagnostic',
                        name: RouteNames.ownerAiDiagnostic,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const AiDiagnosticCenterScreen(),
                      ),
                      GoRoute(
                        path: 'scan',
                        name: RouteNames.ownerAiScan,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const AiScanIdentifyScreen(),
                      ),
                      GoRoute(
                        path: 'toxicity',
                        name: RouteNames.ownerAiToxicity,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            IngredientPlantToxicityScreen(
                              initialSubstance:
                                  state.uri.queryParameters['substance'],
                            ),
                      ),
                    ],
                  ),
                  GoRoute(
                    path: 'lost-mode',
                    name: RouteNames.ownerLostMode,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const ActivateLostModeScreen(),
                  ),
                  GoRoute(
                    path: 'lost-dashboard',
                    name: RouteNames.ownerLostDashboard,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const LostPetDashboardScreen(),
                  ),
                  GoRoute(
                    path: 'search',
                    name: RouteNames.ownerSearch,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const GlobalSearchScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    name: RouteNames.ownerSettings,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const SettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Branch 1 — My Pets
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.ownerPets,
                name: RouteNames.ownerPets,
                builder: (context, state) => const MyPetsListScreen(),
                routes: [
                  GoRoute(
                    path: 'add',
                    name: RouteNames.ownerPetAdd,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const AddPetScreen(),
                  ),
                  GoRoute(
                    path: ':petId',
                    name: RouteNames.ownerPetDetail,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const PetProfileDetailScreen(),
                    routes: [
                      GoRoute(
                        path: 'edit',
                        name: RouteNames.ownerPetEdit,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const EditPetProfileScreen(),
                      ),
                      GoRoute(
                        path: 'settings',
                        name: RouteNames.ownerPetSettings,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => const PetSettingsScreen(),
                      ),
                      GoRoute(
                        path: 'delete',
                        name: RouteNames.ownerPetDelete,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const DeletePetConfirmationScreen(),
                      ),
                      GoRoute(
                        path: 'gallery',
                        name: RouteNames.ownerPetGallery,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) =>
                            const PetMediaGalleryScreen(),
                      ),
                      GoRoute(
                        path: 'sharing',
                        name: RouteNames.ownerPetSharing,
                        parentNavigatorKey: rootNavigatorKey,
                        builder: (context, state) => const PetSharingScreen(),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
          // Branch 2 — Community
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.ownerCommunity,
                name: RouteNames.ownerCommunity,
                builder: (context, state) => CommunityHubScreen(
                  initialPostId: state.uri.queryParameters['postId'],
                  initialCommentId: state.uri.queryParameters['commentId'],
                ),
                routes: [
                  GoRoute(
                    path: 'create-post',
                    name: RouteNames.ownerCommunityCreatePost,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const CreatePostScreen(),
                  ),
                  GoRoute(
                    path: 'discover',
                    name: RouteNames.ownerCommunityDiscover,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const DiscoverFeedScreen(),
                  ),
                  GoRoute(
                    path: 'local',
                    name: RouteNames.ownerCommunityLocal,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const LocalCommunityScreen(),
                  ),
                  GoRoute(
                    path: 'sightings',
                    name: RouteNames.ownerCommunitySightings,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const CommunitySightingsScreen(),
                  ),
                  GoRoute(
                    path: 'lost-found',
                    name: RouteNames.ownerCommunityLostFound,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const LostFoundCommunityScreen(),
                  ),
                  GoRoute(
                    path: 'events',
                    name: RouteNames.ownerCommunityEvents,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const CommunityEventsScreen(),
                  ),
                  GoRoute(
                    path: 'adoption',
                    name: RouteNames.ownerCommunityAdoption,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const PetAdoptionScreen(),
                  ),
                  GoRoute(
                    path: 'messages',
                    name: RouteNames.ownerCommunityMessages,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => CommunityMessagesScreen(
                      initialOtherUserId:
                          state.uri.queryParameters['otherUserId'] ??
                          (state.extra is String
                              ? state.extra as String
                              : null),
                    ),
                  ),
                  GoRoute(
                    path: 'search',
                    name: RouteNames.ownerCommunitySearch,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const CommunitySearchScreen(),
                  ),
                  GoRoute(
                    path: 'achievements',
                    name: RouteNames.ownerCommunityBadges,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const CommunityAchievementsScreen(),
                  ),
                  GoRoute(
                    path: 'saved',
                    name: RouteNames.ownerCommunitySaved,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const SavedContentScreen(),
                  ),
                  GoRoute(
                    path: 'live-feed',
                    name: RouteNames.ownerCommunityLiveFeed,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => const LiveActivityFeedScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    name: RouteNames.ownerCommunitySettings,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const CommunitySettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Branch 3 — Smart Collar
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.ownerCollar,
                name: RouteNames.ownerCollar,
                builder: (context, state) => const SmartCollarDashboardScreen(),
                routes: [
                  GoRoute(
                    path: 'tracking',
                    name: RouteNames.ownerCollarTracking,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const SmartCollarTrackingScreen(),
                  ),
                  GoRoute(
                    path: 'activity',
                    name: RouteNames.ownerCollarActivity,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const SmartCollarActivityScreen(),
                  ),
                  GoRoute(
                    path: 'geofence',
                    name: RouteNames.ownerCollarGeofence,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) => SmartCollarGeofenceScreen(
                      initialRadiusMeters: double.tryParse(
                        state.uri.queryParameters['radius_meters'] ?? '',
                      ),
                    ),
                  ),
                  GoRoute(
                    path: 'diagnostics',
                    name: RouteNames.ownerCollarDiagnostics,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const SmartCollarDiagnosticsScreen(),
                  ),
                  GoRoute(
                    path: 'settings',
                    name: RouteNames.ownerCollarSettings,
                    parentNavigatorKey: rootNavigatorKey,
                    builder: (context, state) =>
                        const SmartCollarSettingsScreen(),
                  ),
                ],
              ),
            ],
          ),
          // Branch 4 — Profile
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: RoutePaths.ownerProfile,
                name: RouteNames.ownerProfile,
                builder: (context, state) => const ProfileScreen(),
              ),
            ],
          ),
        ],
      ),

      // ── Veterinarian portal ────────────────────────────────────
      GoRoute(
        path: RoutePaths.vetHome,
        name: RouteNames.vetHome,
        builder: (context, state) => const VetDashboardScreen(),
        routes: [
          GoRoute(
            path: 'queue',
            name: RouteNames.vetQueue,
            builder: (context, state) => const PatientQueueScreen(),
          ),
          GoRoute(
            path: 'appointments',
            name: RouteNames.vetAppointments,
            builder: (context, state) => const TodaysAppointmentsScreen(),
            routes: [
              GoRoute(
                path: 'schedule',
                name: RouteNames.vetAppointmentSchedule,
                builder: (context, state) =>
                    const AppointmentManagementScreen(),
              ),
            ],
          ),
          GoRoute(
            path: 'patients',
            name: RouteNames.vetPatients,
            builder: (context, state) => const PatientRegistryScreen(),
            routes: [
              GoRoute(
                path: ':patientId',
                name: RouteNames.vetPatientDetail,
                builder: (context, state) => PatientMedicalRecordScreen(
                  patientId: state.pathParameters['patientId'] ?? 'p1',
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'consultation/:appointmentId',
            name: RouteNames.vetConsultation,
            builder: (context, state) {
              final pathId = state.pathParameters['appointmentId'];
              final queryId = state.uri.queryParameters['appointmentId'];
              final id =
                  (pathId != null &&
                      pathId != ':appointmentId' &&
                      pathId.isNotEmpty)
                  ? pathId
                  : (queryId ?? 'c1');
              return ConsultationWorkspaceScreen(appointmentId: id);
            },
          ),
          GoRoute(
            path: 'prescription/create',
            name: RouteNames.vetPrescription,
            builder: (context, state) => const DigitalPrescriptionScreen(),
          ),
          GoRoute(
            path: 'treatment-plan',
            name: RouteNames.vetTreatmentPlan,
            builder: (context, state) => VetTreatmentPlanScreen(
              patientId:
                  (state.extra is String ? state.extra as String : null) ??
                  state.uri.queryParameters['patientId'],
            ),
          ),
          GoRoute(
            path: 'clinic',
            name: RouteNames.vetClinicManagement,
            builder: (context, state) => const ClinicManagementScreen(),
          ),
          GoRoute(
            path: 'pharmacy',
            name: RouteNames.vetPharmacy,
            builder: (context, state) => const InventoryPharmacyScreen(),
          ),
          GoRoute(
            path: 'analytics',
            name: RouteNames.vetAnalytics,
            builder: (context, state) => const ClinicAnalyticsScreen(),
          ),
          GoRoute(
            path: 'profile',
            name: RouteNames.vetProfile,
            builder: (context, state) => const VetProfileScreen(),
          ),
          GoRoute(
            path: 'settings',
            name: RouteNames.vetSettings,
            builder: (context, state) => const VetSettingsScreen(),
          ),
          GoRoute(
            path: 'community',
            name: RouteNames.vetCommunity,
            builder: (context, state) =>
                const CommunityHubScreen(portalRole: AppPortal.veterinarian),
          ),
          GoRoute(
            path: 'community/messages',
            name: RouteNames.vetCommunityMessages,
            builder: (context, state) => CommunityMessagesScreen(
              initialOtherUserId: state.uri.queryParameters['otherUserId'],
            ),
          ),
          GoRoute(
            path: 'notifications',
            name: RouteNames.vetNotifications,
            builder: (context, state) =>
                const NotificationsScreen(portalRole: AppPortal.veterinarian),
          ),
        ],
      ),

      // ── Volunteer & Rescue portal ──────────────────────────────
      GoRoute(
        path: RoutePaths.rescueHome,
        name: RouteNames.rescueHome,
        builder: (context, state) => const MissionDashboardScreen(),
        routes: [
          GoRoute(
            path: 'operations',
            name: RouteNames.rescueOperations,
            builder: (context, state) => const ActiveRescueOperationsScreen(),
          ),
          GoRoute(
            path: 'requests',
            name: RouteNames.rescueRequests,
            builder: (context, state) => const NearbyRescueRequestsScreen(),
          ),
          GoRoute(
            path: 'eoc',
            name: RouteNames.rescueEmergencyOps,
            builder: (context, state) =>
                const EmergencyOperationsCenterScreen(),
          ),
          GoRoute(
            path: 'reports',
            name: RouteNames.rescueReports,
            builder: (context, state) => const RescueCommunityReportsScreen(),
          ),
          GoRoute(
            path: 'missions/:missionId',
            name: RouteNames.rescueMissionDetail,
            builder: (context, state) => MissionDetailsScreen(
              missionId: state.pathParameters['missionId'] ?? 'm1',
            ),
            routes: [
              GoRoute(
                path: 'accepted',
                name: RouteNames.rescueMissionAccepted,
                builder: (context, state) => MissionAcceptedScreen(
                  missionId: state.pathParameters['missionId'] ?? 'm1',
                ),
              ),
              GoRoute(
                path: 'completed',
                name: RouteNames.rescueMissionCompleted,
                builder: (context, state) => MissionCompletedScreen(
                  missionId: state.pathParameters['missionId'] ?? 'm1',
                ),
              ),
            ],
          ),
          GoRoute(
            path: 'history',
            name: RouteNames.rescueHistory,
            builder: (context, state) => const RescueHistoryScreen(),
          ),
          GoRoute(
            path: 'network',
            name: RouteNames.rescueNetwork,
            builder: (context, state) => const VolunteerNetworkScreen(),
          ),
          GoRoute(
            path: 'profile',
            name: RouteNames.rescueProfile,
            builder: (context, state) => const VolunteerProfileScreen(),
          ),
          GoRoute(
            path: 'achievements',
            name: RouteNames.rescueAchievements,
            builder: (context, state) => const VolunteerAchievementsScreen(),
          ),
          GoRoute(
            path: 'assistance',
            name: RouteNames.rescueAssistance,
            builder: (context, state) => const VolunteerAssistanceScreen(),
          ),
          GoRoute(
            path: 'sharing',
            name: RouteNames.rescueSharing,
            builder: (context, state) => const PetSharingPermissionsScreen(),
          ),
          GoRoute(
            path: 'settings',
            name: RouteNames.rescueSettings,
            builder: (context, state) => const VolunteerSettingsScreen(),
          ),
          GoRoute(
            path: 'community',
            name: RouteNames.rescueCommunity,
            builder: (context, state) =>
                const CommunityHubScreen(portalRole: AppPortal.volunteerRescue),
          ),
          GoRoute(
            path: 'community/messages',
            name: RouteNames.rescueCommunityMessages,
            builder: (context, state) => CommunityMessagesScreen(
              initialOtherUserId: state.uri.queryParameters['otherUserId'],
            ),
          ),
          GoRoute(
            path: 'notifications',
            name: RouteNames.rescueNotifications,
            builder: (context, state) => const NotificationsScreen(
              portalRole: AppPortal.volunteerRescue,
            ),
          ),
        ],
      ),

      // ── Administrator portal ───────────────────────────────────
      GoRoute(
        path: RoutePaths.adminHome,
        name: RouteNames.adminHome,
        builder: (context, state) => const AdminUserManagementScreen(),
        routes: [
          GoRoute(
            path: 'users',
            name: RouteNames.adminUsers,
            builder: (context, state) => const AdminUserManagementScreen(),
          ),
          GoRoute(
            path: 'moderation',
            name: RouteNames.adminModeration,
            builder: (context, state) => const AdminCommunityModerationScreen(),
          ),
          GoRoute(
            path: 'security',
            name: RouteNames.adminSecurity,
            builder: (context, state) => const AdminSecurityCenterScreen(),
          ),
          GoRoute(
            path: 'health',
            name: RouteNames.adminHealth,
            builder: (context, state) => const AdminPlatformHealthScreen(),
          ),
          GoRoute(
            path: 'audit-logs',
            name: RouteNames.adminAuditLogs,
            builder: (context, state) => const AdminAuditLogsScreen(),
          ),
          GoRoute(
            path: 'reports',
            name: RouteNames.adminReports,
            builder: (context, state) => const AdminPlatformReportsScreen(),
          ),
          GoRoute(
            path: 'staff',
            name: RouteNames.adminStaff,
            builder: (context, state) => const AdminStaffManagementScreen(),
          ),
          GoRoute(
            path: 'content',
            name: RouteNames.adminContent,
            builder: (context, state) => const AdminContentManagementScreen(),
          ),
          GoRoute(
            path: 'settings',
            name: RouteNames.adminSettings,
            builder: (context, state) => const AdminPlatformSettingsScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Re-evaluates [GoRouter] redirects only when the authenticated user ID
/// changes, the verified server profile finishes loading/errors, or an active
/// login/logout transaction settles (ignoring token refresh churn).
class _AuthRouterRefreshNotifier extends ChangeNotifier {
  _AuthRouterRefreshNotifier(Ref ref) {
    ref.listen<String?>(currentUserIdProvider, (_, __) => notifyListeners());
    ref.listen<String?>(
      currentUserProfileProvider.select(
        (a) => a.hasValue
            ? '${a.value?.id}:${a.value?.role.name}'
            : (a.hasError ? 'error' : null),
      ),
      (prev, next) {
        if (prev != next) notifyListeners();
      },
    );
    ref.listen<bool>(authTransitionBusyProvider, (prev, next) {
      if (prev == true && next == false) notifyListeners();
    });
  }
}

/// Listenable adapter retained for backwards compatibility if referenced by
/// external tests or utilities.
class GoRouterRefreshStream extends ChangeNotifier {
  GoRouterRefreshStream(Stream<dynamic> stream) {
    notifyListeners();
    _subscription = stream.asBroadcastStream().listen((_) => notifyListeners());
  }

  late final StreamSubscription<dynamic> _subscription;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
