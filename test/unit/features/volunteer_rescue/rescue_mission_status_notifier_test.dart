import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/volunteer_rescue/presentation/providers/rescue_mission_status_notifier.dart';

void main() {
  group('RescueMissionStatusNotifier Unit Tests', () {
    late RescueMissionStatusNotifier notifier;

    setUp(() {
      notifier = RescueMissionStatusNotifier();
    });

    test('Initializes in clean standby state with zero hardcoded dummy mission', () {
      expect(notifier.state.id, equals('standby'));
      expect(notifier.state.isStandby, isTrue);
      expect(notifier.state.stage, equals(RescueStage.dispatched));
      expect(notifier.state.isBeaconActive, isFalse);
      expect(notifier.state.responders, isEmpty);
      expect(notifier.state.latitude, isNull);
      expect(notifier.state.longitude, isNull);
      expect(notifier.state.beaconDistanceMeters, isNull);
      expect(notifier.state.createdAt, isNull);
    });

    test('Advances rescue mission stage through lifecycle', () async {
      expect(notifier.state.stage, equals(RescueStage.dispatched));

      await notifier.advanceStage();
      expect(notifier.state.stage, equals(RescueStage.enRoute));

      await notifier.advanceStage();
      expect(notifier.state.stage, equals(RescueStage.onScene));

      await notifier.advanceStage();
      expect(notifier.state.stage, equals(RescueStage.petSecured));

      await notifier.advanceStage();
      expect(notifier.state.stage, equals(RescueStage.atClinic));
    });

    test('Toggles collar beacon locator correctly', () {
      expect(notifier.state.isBeaconActive, isFalse);

      notifier.toggleCollarBeacon();
      expect(notifier.state.isBeaconActive, isTrue);

      notifier.toggleCollarBeacon();
      expect(notifier.state.isBeaconActive, isFalse);
    });

    test('Broadcasts verified civilian sighting update', () {
      notifier.addSighting('Visual Match at Bridge', 'Spotted running near south trail arch.');

      expect(notifier.state.sightingHeadline, equals('Visual Match at Bridge'));
      expect(notifier.state.sightingDetail, contains('south trail arch'));
    });

    test('Dispatches additional volunteer responder to active team', () {
      notifier.addResponder(
        const RescueResponder(
          name: 'Test Responder',
          role: 'K9 Tracker & Handler',
          status: 'Dispatched',
          isLead: false,
        ),
      );

      expect(notifier.state.responders.length, equals(1));
      expect(notifier.state.responders.last.name, equals('Test Responder'));
      expect(notifier.state.responders.last.distanceMeters, isNull);
      expect(notifier.state.responders.last.phone, isNull);
    });
  });
}
