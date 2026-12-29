import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/providers/theme_providers.dart';
import 'package:petconnect_ai/core/services/notification_service.dart';
import 'package:petconnect_ai/core/theme/theme.dart';
import 'package:petconnect_ai/features/auth/presentation/providers/auth_providers.dart';
import 'package:petconnect_ai/features/realtime/domain/entities/user_notification.dart';
import 'package:petconnect_ai/features/realtime/presentation/providers/realtime_providers.dart';
import 'package:petconnect_ai/l10n/app_localizations.dart';
import 'package:petconnect_ai/router/app_router.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Root widget.
///
/// Consumes the router, locale, and theme from the provider graph. The bootstrapper
/// overrides [appConfigProvider] and [supabaseClientProvider] at the root
/// [ProviderScope] before [runApp], so everything downstream can read them.
class App extends ConsumerStatefulWidget {
  const App({super.key});

  @override
  ConsumerState<App> createState() => _AppState();
}

class _AppState extends ConsumerState<App> {
  StreamSubscription<String>? _notificationTapSub;

  static bool _isAllowedRoutePayload(String payload) {
    if (!payload.startsWith('/') || payload.startsWith('//')) return false;
    final uri = Uri.tryParse(payload);
    if (uri == null || uri.hasScheme || uri.hasAuthority) return false;
    const allowedPrefixes = ['/owner', '/vet', '/rescue', '/admin'];
    return allowedPrefixes.any(
      (prefix) => payload == prefix || payload.startsWith('$prefix/'),
    );
  }

  @override
  void initState() {
    super.initState();
    _notificationTapSub = NotificationService.instance.onNotificationTap.listen(
      (payload) {
        if (!mounted) return;
        if (_isAllowedRoutePayload(payload)) {
          ref.read(routerProvider).push(payload);
        }
      },
    );
  }

  @override
  void dispose() {
    _notificationTapSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Route Supabase password recovery links/events straight to `/reset-password`.
    ref.listen<AsyncValue<AuthState>>(authStateChangesProvider, (_, next) {
      next.whenData((authState) {
        if (authState.event == AuthChangeEvent.passwordRecovery && mounted) {
          ref.read(authRecoveryActiveProvider.notifier).state = true;
          ref.read(routerProvider).go(RoutePaths.resetPassword);
        }
      });
    });

    // App-wide live listener for notifications to dispatch real Android OS status-bar notifications
    ref.listen<AsyncValue<UserNotification>>(
      liveUserNotificationsStreamProvider,
      (previous, next) {
        next.whenData((notif) {
          final currentUserId = ref
              .read(supabaseClientProvider)
              .auth
              .currentUser
              ?.id;
          if (currentUserId == null ||
              currentUserId.isEmpty ||
              notif.userId != currentUserId) {
            return;
          }
          ref
              .read(userNotificationsProvider.notifier)
              .addLiveNotification(notif);
          final type = notif.notificationType.toUpperCase();
          final isUrgent =
              type == 'LOST_PET' || type == 'EMERGENCY' || type == 'CRITICAL';
          final portal =
              ref.read(currentUserProfileProvider).valueOrNull?.role ??
              AppPortal.petOwner;
          final payload = switch (portal) {
            AppPortal.veterinarian => '/vet/notifications',
            AppPortal.volunteerRescue => '/rescue/notifications',
            AppPortal.administrator => '/admin',
            AppPortal.petOwner => switch (type) {
              'LOST_PET' ||
              'EMERGENCY' ||
              'CRITICAL' => '/owner/collar/tracking',
              'ADOPTION_INQUIRY' || 'ADOPTION' => '/owner/community/adoption',
              _ => '/owner/notifications',
            },
          };
          NotificationService.instance.showNotification(
            id: NotificationService.instance.nextNotificationId(),
            title: notif.title,
            body: notif.body,
            payload: payload,
            isUrgent: isUrgent,
          );
        });
      },
    );

    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final accent = ref.watch(accentPaletteProvider);
    final locale = ref.watch(localeProvider);
    final config = ref.watch(appConfigProvider);

    final lightTheme = AppTheme.lightWithAccent(
      accent.primary,
      accent.container,
    );
    final darkTheme = AppTheme.darkWithAccent(accent.primary, accent.container);

    return MaterialApp.router(
      title: config.appName,
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      routerConfig: router,
      builder: (context, child) {
        final mediaQuery = MediaQuery.of(context);
        return MediaQuery(
          data: mediaQuery.copyWith(
            textScaler: mediaQuery.textScaler.clamp(
              minScaleFactor: 0.85,
              maxScaleFactor: 1.15,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
