import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/core/config/app_config.dart';
import 'package:petconnect_ai/core/config/flavor.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/core/utils/logger.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_bottom_nav_bar.dart';
import 'package:petconnect_ai/router/app_router.dart';
import 'package:petconnect_ai/router/route_paths.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MockSupabaseClient extends Mock implements SupabaseClient {}

class _MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  group('Owner shell & nested route configuration', () {
    test('OwnerTab order matches the 5 StatefulShellBranch roots', () {
      expect(
        OwnerTab.values.map((t) => t.routeName).toList(),
        [
          RouteNames.ownerHome,
          RouteNames.ownerPets,
          RouteNames.ownerCommunity,
          RouteNames.ownerCollar,
          RouteNames.ownerProfile,
        ],
      );
      expect(RoutePaths.rescueReports, '/rescue/reports');
    });

    test(
      'every nested route under root-navigator routes specifies parentNavigatorKey',
      () {
        final supabase = _MockSupabaseClient();
        final auth = _MockGoTrueClient();
        when(() => supabase.auth).thenReturn(auth);
        when(() => auth.currentSession).thenReturn(null);
        when(() => auth.currentUser).thenReturn(null);
        when(() => auth.onAuthStateChange)
            .thenAnswer((_) => const Stream<AuthState>.empty());

        final container = ProviderContainer(
          overrides: [
            supabaseClientProvider.overrideWithValue(supabase),
            appConfigProvider.overrideWithValue(
              const AppConfig(
                flavor: Flavor.dev,
                appName: 'PetConnect AI',
                supabaseUrl: 'https://example.supabase.co',
                supabaseAnonKey: 'test-anon-key',
                googleMapsApiKey: '',
                aiEdgeFunctionUrl: '',
                fcmSenderId: '',
                collarIngestUrl: '',
                n8nWebhookBaseUrl: '',
                webBaseUrl: '',
                featureSmartCollar: true,
                featureAiAssistant: true,
              ),
            ),
            loggerProvider.overrideWithValue(AppLogger(isDebuggable: false)),
          ],
        );
        addTearDown(container.dispose);

        final router = container.read(routerProvider);
        final rootKey = router.routerDelegate.navigatorKey;

        final shells =
            router.configuration.routes.whereType<StatefulShellRoute>().toList();
        expect(shells, hasLength(1));

        final branches = shells.single.branches;
        expect(branches, hasLength(5));

        final missingRootKey = <String>[];

        void walk(List<RouteBase> routes, {required bool underRootRoute}) {
          for (final route in routes) {
            if (route is GoRoute) {
              final hasRoot = route.parentNavigatorKey == rootKey;
              if (underRootRoute && !hasRoot) {
                missingRootKey.add(route.name ?? route.path);
              }
              walk(route.routes, underRootRoute: underRootRoute || hasRoot);
            }
          }
        }

        for (final branch in branches) {
          walk(branch.routes, underRootRoute: false);
        }

        expect(
          missingRootKey,
          isEmpty,
          reason:
              'Nested routes under a root-navigator parent must also target rootNavigatorKey: $missingRootKey',
        );
      },
    );
  });
}
