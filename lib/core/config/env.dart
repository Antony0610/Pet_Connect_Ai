/// Typed, read-only accessor over compile-time `--dart-define` configuration.
///
/// Supply values at build/run time using `--dart-define-from-file=config.dev.json`
/// (see `config.example.json`). NEVER bundle `.env` files as Flutter assets and
/// NEVER place server-side secrets (such as `GEMINI_API_KEY` or the Supabase
/// service-role key) in client builds.
abstract final class Env {
  const Env._();

  // ── App / Flavor ───────────────────────────────────────────────
  static const String appEnv = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'dev',
  );
  static const String appName = String.fromEnvironment(
    'APP_NAME',
    defaultValue: 'PetConnect AI',
  );

  // ── Supabase (public client config only) ───────────────────────
  static const String supabaseUrl = String.fromEnvironment('SUPABASE_URL');
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
  );

  // ── Google Maps (platform-restricted key only) ─────────────────
  static const String googleMapsApiKey = String.fromEnvironment(
    'GOOGLE_MAPS_API_KEY',
  );

  // ── AI Edge Function endpoint (Gemini key lives server-side) ───
  static const String aiEdgeFunctionUrl = String.fromEnvironment(
    'AI_EDGE_FUNCTION_URL',
  );

  // ── Firebase Cloud Messaging ───────────────────────────────────
  static const String fcmSenderId = String.fromEnvironment('FCM_SENDER_ID');

  // ── Smart Collar ───────────────────────────────────────────────
  static const String collarIngestUrl = String.fromEnvironment(
    'COLLAR_INGEST_URL',
  );

  // ── n8n Automation ─────────────────────────────────────────────
  static const String n8nWebhookBaseUrl = String.fromEnvironment(
    'N8N_WEBHOOK_BASE_URL',
  );

  // ── Web Portal & Dynamic QR URLs ───────────────────────────────
  static const String webBaseUrl = String.fromEnvironment(
    'WEB_BASE_URL',
    defaultValue: 'https://petconnectai.vercel.app',
  );

  // ── Feature Flags ──────────────────────────────────────────────
  static const bool featureSmartCollar = bool.fromEnvironment(
    'FEATURE_SMART_COLLAR',
    defaultValue: true,
  );
  static const bool featureAiAssistant = bool.fromEnvironment(
    'FEATURE_AI_ASSISTANT',
    defaultValue: true,
  );
}
