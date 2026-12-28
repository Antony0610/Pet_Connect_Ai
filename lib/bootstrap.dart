import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/app.dart';
import 'package:petconnect_ai/core/config/app_config.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/services/notification_service.dart';
import 'package:petconnect_ai/core/services/secure_supabase_storage.dart';
import 'package:petconnect_ai/core/utils/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Initializes all app dependencies and runs the widget tree.
///
/// Called once from `main()`. Reads compile-time config from `--dart-define` /
/// `--dart-define-from-file`, validates config, initializes Supabase, and
/// mounts the root [ProviderScope] with overrides for [AppConfig],
/// [SupabaseClient], and [SharedPreferences].
///
/// If anything fails during bootstrap (missing keys, Supabase init error),
/// the app displays a full-screen error rather than proceeding.
Future<void> bootstrap() async {
  // ── Flutter binding ────────────────────────────────────────────
  WidgetsFlutterBinding.ensureInitialized();

  // ── System UI ──────────────────────────────────────────────────
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // ── Assemble config ────────────────────────────────────────────
  final config = AppConfig.fromEnv();
  final logger = AppLogger(isDebuggable: config.isDebuggable);

  // ── Global error handling ──────────────────────────────────────
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    logger.error(
      'Unhandled FlutterError: ${details.exceptionAsString()}',
      details.exception,
      details.stack,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    logger.fatal('Unhandled PlatformDispatcher error', error, stack);
    return true;
  };

  // Validate required public keys
  if (!config.hasValidSupabaseConfig) {
    _showFatalError(
      'Missing required compile-time configuration:\n'
      '${config.missingRequiredKeys.join(', ')}\n\n'
      'Run with --dart-define-from-file=config.dev.json '
      '(see config.example.json).',
    );
    return;
  }

  logger.info('🚀 Bootstrapping ${config.appName} (${config.flavor.name})');

  // ── Initialize Supabase ────────────────────────────────────────
  final secureStorage = SecureSupabaseLocalStorage();
  try {
    await Supabase.initialize(
      url: config.supabaseUrl,
      // The project's .env supplies a legacy anon key (JWT format). Migrating
      // to `publishableKey` requires rotating to the new `sb_publishable_…`
      // key format first; tracked for a later backend task.
      // ignore: deprecated_member_use
      anonKey: config.supabaseAnonKey,
      authOptions: FlutterAuthClientOptions(localStorage: secureStorage),
      debug: config.isDebuggable,
    );
    logger.info('✓ Supabase initialized');
  } catch (e, stack) {
    logger.warning(
      'Supabase init failed on first attempt — clearing persisted session & retrying once: $e',
    );
    try {
      await secureStorage.removePersistedSession();
      await Supabase.initialize(
        url: config.supabaseUrl,
        // ignore: deprecated_member_use
        anonKey: config.supabaseAnonKey,
        authOptions: FlutterAuthClientOptions(localStorage: secureStorage),
        debug: config.isDebuggable,
      );
      logger.info('✓ Supabase initialized after storage recovery');
    } catch (retryError, retryStack) {
      logger.error('✗ Supabase initialization failed', retryError, retryStack);
      _showFatalError('Failed to connect to backend.\n\n$retryError');
      return;
    }
    // Original stack logged only in debug builds via warning above.
    assert(stack.toString().isNotEmpty);
  }

  // ── Local key/value storage ────────────────────────────────────
  final SharedPreferences prefs;
  try {
    prefs = await SharedPreferences.getInstance();
    logger.info('✓ SharedPreferences ready');
  } catch (e, stack) {
    logger.error('✗ SharedPreferences initialization failed', e, stack);
    _showFatalError('Failed to initialize local storage.\n\n$e');
    return;
  }

  // ── Local notifications ────────────────────────────────────────
  try {
    await NotificationService.instance.initialize();
    logger.info('✓ NotificationService initialized');
  } catch (e) {
    logger.warning('NotificationService init warning: $e');
  }

  // ── Run app ────────────────────────────────────────────────────
  runApp(
    ProviderScope(
      overrides: [
        // Override the stub providers with the real initialized instances.
        appConfigProvider.overrideWithValue(config),
        supabaseClientProvider.overrideWithValue(Supabase.instance.client),
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const App(),
    ),
  );
}

/// Displays a full-screen error when bootstrap fails.
void _showFatalError(String message) {
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.red.shade50,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.error_outline, size: 64, color: Colors.red.shade700),
                const SizedBox(height: 24),
                Text(
                  'Startup Error',
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.red.shade900,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.red.shade800),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
