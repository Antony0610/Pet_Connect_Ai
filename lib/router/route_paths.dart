/// Canonical route paths and names for the entire app.
///
/// Every navigable location is declared here as a `static const` so call sites
/// reference symbols, never string literals. Paths are grouped by portal.
/// Route *names* (used with `context.goNamed`) mirror the path leaf.
///
/// NOTE: These are the navigation contracts only. Screen widgets are stubbed
/// during the foundation phase and filled in during each feature's phase.
abstract final class RoutePaths {
  const RoutePaths._();

  // ── Root / shared ──────────────────────────────────────────────
  static const String splash = '/';
  static const String onboarding = '/onboarding';
  static const String globalSearch = '/search';

  // ── Auth ───────────────────────────────────────────────────────
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String roleSelection = '/role-selection';
  static const String otpVerification = '/verify-otp';
  static const String welcomeSuccess = '/welcome';
  static const String initialPetSetup = '/pet-setup';

  // ── Pet Owner portal (primary) ─────────────────────────────────
  static const String ownerHome = '/owner';
  static const String ownerPets = '/owner/pets';
  static const String ownerPetAdd = '/owner/pets/add';
  static const String ownerPetDetail = '/owner/pets/:petId';
  static const String ownerPetEdit = '/owner/pets/:petId/edit';
  static const String ownerPetSettings = '/owner/pets/:petId/settings';
  static const String ownerPetDelete = '/owner/pets/:petId/delete';
  static const String ownerPetGallery = '/owner/pets/:petId/gallery';
  static const String ownerPetSharing = '/owner/pets/:petId/sharing';
  static const String ownerLostDashboard = '/owner/lost-dashboard';
  static const String ownerHealth = '/owner/health';
  static const String ownerHealthMedical = '/owner/health/medical';
  static const String ownerHealthVaccinations = '/owner/health/vaccinations';
  static const String ownerHealthTimeline = '/owner/health/timeline';
  static const String ownerHealthGrowth = '/owner/health/growth';
  static const String ownerHealthVault = '/owner/health/vault';
  static const String ownerHealthTreatment = '/owner/health/treatment';
  static const String ownerAi = '/owner/ai';
  static const String ownerAiAssistant = '/owner/ai';
  static const String ownerAiChat = '/owner/ai/chat';
  static const String ownerAiInsights = '/owner/ai/insights';
  static const String ownerAiRecommendations = '/owner/ai/recommendations';
  static const String ownerAiReports = '/owner/ai/reports';
  static const String ownerAiHistory = '/owner/ai/history';
  static const String ownerAiAnalysis = '/owner/ai/analysis';
  static const String ownerAiDiagnostic = '/owner/ai/diagnostic';
  static const String ownerAiScan = '/owner/ai/scan';
  static const String ownerAiToxicity = '/owner/ai/toxicity';
  static const String ownerCollar = '/owner/collar';
  static const String ownerCollarTracking = '/owner/collar/tracking';
  static const String ownerCollarActivity = '/owner/collar/activity';
  static const String ownerCollarGeofence = '/owner/collar/geofence';
  static const String ownerCollarDiagnostics = '/owner/collar/diagnostics';
  static const String ownerCollarSettings = '/owner/collar/settings';
  static const String ownerLostMode = '/owner/lost-mode';
  static const String ownerCommunity = '/owner/community';
  static const String ownerCommunityCreatePost = '/owner/community/create-post';
  static const String ownerCommunityDiscover = '/owner/community/discover';
  static const String ownerCommunityLocal = '/owner/community/local';
  static const String ownerCommunitySightings = '/owner/community/sightings';
  static const String ownerCommunityLostFound = '/owner/community/lost-found';
  static const String ownerCommunityEvents = '/owner/community/events';
  static const String ownerCommunityAdoption = '/owner/community/adoption';
  static const String ownerCommunityMessages = '/owner/community/messages';
  static const String ownerCommunitySearch = '/owner/community/search';
  static const String ownerCommunityBadges = '/owner/community/achievements';
  static const String ownerCommunitySaved = '/owner/community/saved';
  static const String ownerCommunityLiveFeed = '/owner/community/live-feed';
  static const String ownerCommunitySettings = '/owner/community/settings';
  static const String ownerNotifications = '/owner/notifications';
  static const String ownerSearch = '/owner/search';
  static const String ownerProfile = '/owner/profile';
  static const String ownerSettings = '/owner/settings';

  // ── Veterinarian portal ────────────────────────────────────────
  static const String vetHome = '/vet';
  static const String vetQueue = '/vet/queue';
  static const String vetAppointments = '/vet/appointments';
  static const String vetAppointmentSchedule = '/vet/appointments/schedule';
  static const String vetPatients = '/vet/patients';
  static const String vetPatientDetail = '/vet/patients/:patientId';
  static const String vetConsultation = '/vet/consultation/:appointmentId';
  static String vetConsultationPath(String appointmentId) =>
      '/vet/consultation/$appointmentId';
  static const String vetPrescription = '/vet/prescription/create';
  static const String vetTreatmentPlan = '/vet/treatment-plan';
  static const String vetClinicManagement = '/vet/clinic';
  static const String vetPharmacy = '/vet/pharmacy';
  static const String vetAnalytics = '/vet/analytics';
  static const String vetProfile = '/vet/profile';
  static const String vetSettings = '/vet/settings';
  static const String vetCommunity = '/vet/community';
  static const String vetCommunityMessages = '/vet/community/messages';
  static const String vetNotifications = '/vet/notifications';

  // ── Volunteer & Rescue portal ──────────────────────────────────
  static const String rescueHome = '/rescue';
  static const String rescueOperations = '/rescue/operations';
  static const String rescueRequests = '/rescue/requests';
  static const String rescueEmergencyOps = '/rescue/eoc';
  static const String rescueReports = '/rescue/reports';
  static const String rescueMissionDetail = '/rescue/missions/:missionId';
  static const String rescueMissionAccepted =
      '/rescue/missions/:missionId/accepted';
  static const String rescueMissionCompleted =
      '/rescue/missions/:missionId/completed';
  static const String rescueHistory = '/rescue/history';
  static const String rescueNetwork = '/rescue/network';
  static const String rescueProfile = '/rescue/profile';
  static const String rescueAchievements = '/rescue/achievements';
  static const String rescueAssistance = '/rescue/assistance';
  static const String rescueSharing = '/rescue/sharing';
  static const String rescueSettings = '/rescue/settings';
  static const String rescueCommunity = '/rescue/community';
  static const String rescueCommunityMessages = '/rescue/community/messages';
  static const String rescueNotifications = '/rescue/notifications';

  // ── Administrator portal ───────────────────────────────────────
  static const String adminHome = '/admin';
  static const String adminUsers = '/admin/users';
  static const String adminModeration = '/admin/moderation';
  static const String adminSecurity = '/admin/security';
  static const String adminHealth = '/admin/health';
  static const String adminAuditLogs = '/admin/audit-logs';
  static const String adminReports = '/admin/reports';
  static const String adminStaff = '/admin/staff';
  static const String adminContent = '/admin/content';
  static const String adminSettings = '/admin/settings';

  // ── Public QR Landing Destinations ────────────────────────────
  static const String publicMissing = '/missing/:id';
  static const String publicMissingQuery = '/missing';
  static const String publicEmergency = '/emergency/:id';
  static const String publicEmergencyQuery = '/emergency';
  static const String publicPassport = '/passport/:id';
  static const String publicPassportQuery = '/passport';
  static const String publicAdopt = '/adopt/:id';
  static const String publicAdoptQuery = '/adopt';
  static const String publicVerifyVaccine = '/verify/vaccine/:id';
  static const String publicVerify = '/verify/:id';
  static const String publicVerifyQuery = '/verify';
  static const String publicVerifyHtml = '/verify.html';

  // ── Error ──────────────────────────────────────────────────────
  static const String notFound = '/404';
}

/// Route names for named navigation.
abstract final class RouteNames {
  const RouteNames._();

  static const String splash = 'splash';
  static const String onboarding = 'onboarding';
  static const String globalSearch = 'globalSearch';

  static const String login = 'login';
  static const String register = 'register';
  static const String forgotPassword = 'forgotPassword';
  static const String resetPassword = 'resetPassword';
  static const String roleSelection = 'roleSelection';
  static const String otpVerification = 'otpVerification';
  static const String welcomeSuccess = 'welcomeSuccess';
  static const String initialPetSetup = 'initialPetSetup';

  // ── Public QR Landing Destinations ────────────────────────────
  static const String publicMissing = 'publicMissing';
  static const String publicMissingQuery = 'publicMissingQuery';
  static const String publicEmergency = 'publicEmergency';
  static const String publicEmergencyQuery = 'publicEmergencyQuery';
  static const String publicPassport = 'publicPassport';
  static const String publicPassportQuery = 'publicPassportQuery';
  static const String publicAdopt = 'publicAdopt';
  static const String publicAdoptQuery = 'publicAdoptQuery';
  static const String publicVerifyVaccine = 'publicVerifyVaccine';
  static const String publicVerify = 'publicVerify';
  static const String publicVerifyQuery = 'publicVerifyQuery';
  static const String publicVerifyHtml = 'publicVerifyHtml';

  static const String ownerHome = 'ownerHome';
  static const String ownerPets = 'ownerPets';
  static const String ownerPetAdd = 'ownerPetAdd';
  static const String ownerPetDetail = 'ownerPetDetail';
  static const String ownerPetEdit = 'ownerPetEdit';
  static const String ownerPetSettings = 'ownerPetSettings';
  static const String ownerPetDelete = 'ownerPetDelete';
  static const String ownerPetGallery = 'ownerPetGallery';
  static const String ownerPetSharing = 'ownerPetSharing';
  static const String ownerLostDashboard = 'ownerLostDashboard';
  static const String ownerHealth = 'ownerHealth';
  static const String ownerHealthMedical = 'ownerHealthMedical';
  static const String ownerHealthVaccinations = 'ownerHealthVaccinations';
  static const String ownerHealthTimeline = 'ownerHealthTimeline';
  static const String ownerHealthGrowth = 'ownerHealthGrowth';
  static const String ownerHealthVault = 'ownerHealthVault';
  static const String ownerHealthTreatment = 'ownerHealthTreatment';
  static const String ownerAiAssistant = 'ownerAiAssistant';
  static const String ownerAiChat = 'ownerAiChat';
  static const String ownerAiInsights = 'ownerAiInsights';
  static const String ownerAiRecommendations = 'ownerAiRecommendations';
  static const String ownerAiReports = 'ownerAiReports';
  static const String ownerAiHistory = 'ownerAiHistory';
  static const String ownerAiAnalysis = 'ownerAiAnalysis';
  static const String ownerAiDiagnostic = 'ownerAiDiagnostic';
  static const String ownerAiScan = 'ownerAiScan';
  static const String ownerAiToxicity = 'ownerAiToxicity';
  static const String ownerCollar = 'ownerCollar';
  static const String ownerCollarTracking = 'ownerCollarTracking';
  static const String ownerCollarActivity = 'ownerCollarActivity';
  static const String ownerCollarGeofence = 'ownerCollarGeofence';
  static const String ownerCollarDiagnostics = 'ownerCollarDiagnostics';
  static const String ownerCollarSettings = 'ownerCollarSettings';
  static const String ownerLostMode = 'ownerLostMode';
  static const String ownerCommunity = 'ownerCommunity';
  static const String ownerCommunityCreatePost = 'ownerCommunityCreatePost';
  static const String ownerCommunityDiscover = 'ownerCommunityDiscover';
  static const String ownerCommunityLocal = 'ownerCommunityLocal';
  static const String ownerCommunitySightings = 'ownerCommunitySightings';
  static const String ownerCommunityLostFound = 'ownerCommunityLostFound';
  static const String ownerCommunityEvents = 'ownerCommunityEvents';
  static const String ownerCommunityAdoption = 'ownerCommunityAdoption';
  static const String ownerCommunityMessages = 'ownerCommunityMessages';
  static const String ownerCommunitySearch = 'ownerCommunitySearch';
  static const String ownerCommunityBadges = 'ownerCommunityBadges';
  static const String ownerCommunitySaved = 'ownerCommunitySaved';
  static const String ownerCommunityLiveFeed = 'ownerCommunityLiveFeed';
  static const String ownerCommunitySettings = 'ownerCommunitySettings';
  static const String ownerNotifications = 'ownerNotifications';
  static const String ownerSearch = 'ownerSearch';
  static const String ownerProfile = 'ownerProfile';
  static const String ownerSettings = 'ownerSettings';

  static const String vetHome = 'vetHome';
  static const String vetQueue = 'vetQueue';
  static const String vetAppointments = 'vetAppointments';
  static const String vetAppointmentSchedule = 'vetAppointmentSchedule';
  static const String vetPatients = 'vetPatients';
  static const String vetPatientDetail = 'vetPatientDetail';
  static const String vetConsultation = 'vetConsultation';
  static const String vetPrescription = 'vetPrescription';
  static const String vetTreatmentPlan = 'vetTreatmentPlan';
  static const String vetClinicManagement = 'vetClinicManagement';
  static const String vetPharmacy = 'vetPharmacy';
  static const String vetAnalytics = 'vetAnalytics';
  static const String vetProfile = 'vetProfile';
  static const String vetSettings = 'vetSettings';
  static const String vetCommunity = 'vetCommunity';
  static const String vetCommunityMessages = 'vetCommunityMessages';
  static const String vetNotifications = 'vetNotifications';

  static const String rescueHome = 'rescueHome';
  static const String rescueOperations = 'rescueOperations';
  static const String rescueRequests = 'rescueRequests';
  static const String rescueEmergencyOps = 'rescueEmergencyOps';
  static const String rescueReports = 'rescueReports';
  static const String rescueMissionDetail = 'rescueMissionDetail';
  static const String rescueMissionAccepted = 'rescueMissionAccepted';
  static const String rescueMissionCompleted = 'rescueMissionCompleted';
  static const String rescueHistory = 'rescueHistory';
  static const String rescueNetwork = 'rescueNetwork';
  static const String rescueProfile = 'rescueProfile';
  static const String rescueAchievements = 'rescueAchievements';
  static const String rescueAssistance = 'rescueAssistance';
  static const String rescueSharing = 'rescueSharing';
  static const String rescueSettings = 'rescueSettings';
  static const String rescueCommunity = 'rescueCommunity';
  static const String rescueCommunityMessages = 'rescueCommunityMessages';
  static const String rescueNotifications = 'rescueNotifications';

  static const String adminHome = 'adminHome';
  static const String adminUsers = 'adminUsers';
  static const String adminModeration = 'adminModeration';
  static const String adminSecurity = 'adminSecurity';
  static const String adminHealth = 'adminHealth';
  static const String adminAuditLogs = 'adminAuditLogs';
  static const String adminReports = 'adminReports';
  static const String adminStaff = 'adminStaff';
  static const String adminContent = 'adminContent';
  static const String adminSettings = 'adminSettings';
}
