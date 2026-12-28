import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/core/theme/portal_theme.dart';
import 'package:petconnect_ai/features/auth/domain/entities/user_profile.dart';
import 'package:petconnect_ai/router/route_guard.dart';
import 'package:petconnect_ai/router/route_paths.dart';

void main() {
  group('RouteGuard Unit Tests', () {
    test('portalHome maps AppPortal roles to correct portal home routes', () {
      expect(RouteGuard.portalHome(AppPortal.petOwner), RoutePaths.ownerHome);
      expect(RouteGuard.portalHome(AppPortal.veterinarian), RoutePaths.vetHome);
      expect(
        RouteGuard.portalHome(AppPortal.volunteerRescue),
        RoutePaths.rescueHome,
      );
      expect(
        RouteGuard.portalHome(AppPortal.administrator),
        RoutePaths.adminHome,
      );
    });

    test('isPortalAuthorized enforces cross-portal RBAC isolation', () {
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.adminHome, AppPortal.petOwner),
        isFalse,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.vetHome, AppPortal.petOwner),
        isFalse,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.rescueHome, AppPortal.petOwner),
        isFalse,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.ownerHome, AppPortal.petOwner),
        isTrue,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.vetHome, AppPortal.veterinarian),
        isTrue,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.adminUsers, AppPortal.veterinarian),
        isFalse,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.rescueHome, AppPortal.volunteerRescue),
        isTrue,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.adminHome, AppPortal.administrator),
        isTrue,
      );
      expect(
        RouteGuard.isPortalAuthorized(RoutePaths.vetHome, AppPortal.administrator),
        isTrue,
      );
      // Segment-bounded checks prevent prefix collisions on similar names
      expect(
        RouteGuard.isPortalAuthorized('/admin-info', AppPortal.petOwner),
        isTrue,
      );
      expect(
        RouteGuard.isPortalAuthorized('/vet-guide', AppPortal.petOwner),
        isTrue,
      );
      expect(
        RouteGuard.isPortalAuthorized('/rescue/missions', AppPortal.petOwner),
        isFalse,
      );
    });

    test(
      'AppPortalExtension converts to and from database role strings correctly',
      () {
        expect(AppPortal.petOwner.toDbRole(), 'pet_owner');
        expect(AppPortal.veterinarian.toDbRole(), 'veterinarian');
        expect(AppPortal.volunteerRescue.toDbRole(), 'volunteer_rescue');
        expect(AppPortal.administrator.toDbRole(), 'administrator');

        expect(AppPortalExtension.fromDbRole('pet_owner'), AppPortal.petOwner);
        expect(
          AppPortalExtension.fromDbRole('veterinarian'),
          AppPortal.veterinarian,
        );
        expect(
          AppPortalExtension.fromDbRole('volunteer_rescue'),
          AppPortal.volunteerRescue,
        );
        expect(
          AppPortalExtension.fromDbRole('administrator'),
          AppPortal.administrator,
        );
        expect(AppPortalExtension.fromDbRole(null), AppPortal.petOwner);
        expect(AppPortalExtension.fromDbRole('unknown'), AppPortal.petOwner);
      },
    );
  });
}
