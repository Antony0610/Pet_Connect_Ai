import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/veterinarian/presentation/providers/patient_queue_notifier.dart';

void main() {
  group('PatientQueueNotifier Unit Tests', () {
    late PatientQueueNotifier notifier;

    setUp(() {
      notifier = PatientQueueNotifier();
    });

    test('Initializes empty with zero hardcoded dummy patients', () {
      expect(notifier.state, isEmpty);
    });

    test(
      'Advances patient through clinical triage workflow correctly',
      () async {
        await notifier.addPatient(
          name: 'Buddy',
          breedAge: 'Labrador • 3y',
          species: 'Canine',
          priority: TriagePriority.routine,
          reason: 'Annual checkup',
          ownerName: 'Test Owner',
          ownerPhone: '',
        );

        final addedId = notifier.state.single.id;
        expect(notifier.state.single.status, equals(TriageStatus.waiting));
        // Never fabricates vitals when not provided
        expect(notifier.state.single.temperatureC, isNull);
        expect(notifier.state.single.heartRateBpm, isNull);

        await notifier.advanceStatus(addedId);
        expect(notifier.state.single.status, equals(TriageStatus.inTriage));

        await notifier.advanceStatus(addedId);
        expect(
          notifier.state.single.status,
          equals(TriageStatus.inConsultation),
        );

        await notifier.advanceStatus(addedId);
        expect(notifier.state.single.status, equals(TriageStatus.discharged));
      },
    );

    test('Inserts critical emergency patient at head of queue', () async {
      await notifier.addPatient(
        name: 'Luna',
        breedAge: 'Domestic Shorthair • 2y',
        species: 'Feline',
        priority: TriagePriority.routine,
        reason: 'Vaccination',
        ownerName: 'Test Owner A',
        ownerPhone: '',
      );
      await notifier.addPatient(
        name: 'Thor',
        breedAge: 'German Shepherd • 4y',
        species: 'Canine',
        priority: TriagePriority.critical,
        reason: 'Gastric Dilatation-Volvulus (GDV) Emergency',
        ownerName: 'Test Owner B',
        ownerPhone: '',
      );

      expect(notifier.state.first.name, equals('Thor'));
      expect(notifier.state.first.priority, equals(TriagePriority.critical));
    });

    test('Removes patient from queue cleanly', () async {
      await notifier.addPatient(
        name: 'Charlie',
        breedAge: 'Beagle • 5y',
        species: 'Canine',
        priority: TriagePriority.urgent,
        reason: 'Limping',
        ownerName: 'Test Owner',
        ownerPhone: '',
      );
      final id = notifier.state.single.id;

      await notifier.removePatient(id);
      expect(notifier.state.any((p) => p.id == id), isFalse);
    });
  });
}
