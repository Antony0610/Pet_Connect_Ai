import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/medication_adherence_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MedicationAdherenceNotifier Unit Tests', () {
    late SharedPreferences prefs;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    test('starts honestly empty with 0.0 completion rate when unconfigured', () {
      final notifier = MedicationAdherenceNotifier(prefs, 'pet-123');

      expect(notifier.state, isEmpty);
      expect(notifier.completionRate, equals(0.0));
    });

    test('toggleItem updates completion status and computes adherence rate',
        () async {
      final notifier = MedicationAdherenceNotifier(prefs, 'pet-123');
      await notifier.addItem(
        title: 'Ear Drops',
        dosage: '2 drops',
        scheduledTime: '08:00 AM',
      );
      await notifier.addItem(
        title: 'Joint Chew',
        dosage: '1 tablet',
        scheduledTime: '06:00 PM',
      );
      final firstItemId = notifier.state.first.id;

      await notifier.toggleItem(firstItemId);
      expect(notifier.state.first.isCompleted, isTrue);
      expect(notifier.completionRate, closeTo(0.5, 0.01));

      await notifier.toggleItem(firstItemId);
      expect(notifier.state.first.isCompleted, isFalse);
      expect(notifier.completionRate, equals(0.0));
    });

    test('completing all added items yields 1.0 completion rate', () async {
      final notifier = MedicationAdherenceNotifier(prefs, 'pet-123');
      await notifier.loadStandardWellnessProtocol();

      for (final item in notifier.state) {
        await notifier.toggleItem(item.id);
      }

      expect(notifier.completionRate, equals(1.0));
    });
  });
}
