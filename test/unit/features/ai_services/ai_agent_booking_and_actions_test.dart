import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/ai_services/domain/entities/ai_action_model.dart';
import 'package:petconnect_ai/features/ai_services/presentation/services/ai_action_dispatcher.dart';

void main() {
  group('AppAction extraction & display cleaning', () {
    test('extracts book_consultation action and strips raw fenced block', () {
      const raw = '''
Sure! I can help schedule a visit with Dr. Antony for Harly.

```app_action
{
  "action": "book_consultation",
  "parameters": {
    "vet_name": "dr. Antony",
    "reason": "Annual checkup",
    "date": "2026-12-31"
  }
}
```
''';

      final action = AppAction.extractFromText(raw);
      expect(action, isNotNull);
      expect(action!.type, AppActionType.bookConsultation);
      expect(action.parameters['vet_name'], 'dr. Antony');
      expect(action.parameters['reason'], 'Annual checkup');

      final display = AppAction.cleanDisplayText(raw);
      expect(display, isNot(contains('app_action')));
      expect(display, isNot(contains('"book_consultation"')));
      expect(display, contains('Dr. Antony'));
    });

    test('extracts toxicity and geofence parameters cleanly', () {
      const toxRaw = '''
Chocolate is toxic to dogs.
```app_action
{"action":"calculate_toxicity","parameters":{"substance":"dark chocolate"}}
```
''';
      final tox = AppAction.extractFromText(toxRaw);
      expect(tox?.type, AppActionType.calculateToxicity);
      expect(tox?.parameters['substance'], 'dark chocolate');

      const geoRaw = '''
Setting a tighter zone.
```app_action
{"action":"geofence_alert","parameters":{"radius_meters":250}}
```
''';
      final geo = AppAction.extractFromText(geoRaw);
      expect(geo?.type, AppActionType.geofenceAlert);
      expect(geo?.parameters['radius_meters'], 250);
    });

    test('returns null on unknown action or malformed JSON', () {
      expect(
        AppAction.extractFromText('```app_action\n{"action":"drop_db"}\n```'),
        isNull,
      );
      expect(
        AppAction.extractFromText('```app_action\n{bad json\n```'),
        isNull,
      );
    });
  });

  group('AiActionDispatcher.matchBookableVet', () {
    const vets = [
      BookableVetOption(
        clinicId: 'c-1',
        clinicName: 'Paws & Claws Kochi',
        clinicCity: 'Kochi',
        vetId: 'v-1',
        vetName: 'Meera Nair',
        specialization: 'Dermatology',
      ),
      BookableVetOption(
        clinicId: 'c-2',
        clinicName: 'St. Francis Vet Hospital',
        clinicCity: 'Thrissur',
        vetId: 'v-2',
        vetName: 'Dr. Antony Thomson',
        specialization: 'General Medicine',
      ),
    ];

    test('matches "dr. Antony" case-insensitively stripping Dr. prefix', () {
      final matched = AiActionDispatcher.matchBookableVet(
        vets,
        vetName: 'dr. antony',
      );
      expect(matched?.vetId, 'v-2');
      expect(matched?.clinicId, 'c-2');
    });

    test('matches by exact vetId and clinicId ahead of name', () {
      expect(
        AiActionDispatcher.matchBookableVet(vets, vetId: 'v-1')?.clinicId,
        'c-1',
      );
      expect(
        AiActionDispatcher.matchBookableVet(vets, clinicId: 'c-2')?.vetId,
        'v-2',
      );
    });

    test('matches by clinicName and falls back gracefully', () {
      expect(
        AiActionDispatcher.matchBookableVet(vets, clinicName: 'paws')?.vetId,
        'v-1',
      );
      expect(
        AiActionDispatcher.matchBookableVet(vets, vetName: 'Unknown')?.vetId,
        'v-1',
      );
      expect(AiActionDispatcher.matchBookableVet(const []), isNull);
    });
  });
}
