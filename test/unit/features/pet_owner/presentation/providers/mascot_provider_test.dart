import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/mascot_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MascotStyleNotifier', () {
    test('loads saved mascot style from SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({
        kSelectedAiMascotStyleKey: AiMascotStyle.dog.index,
      });
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(mascotStyleProvider), AiMascotStyle.dog);
    });

    test('persists style changes and falls back on out-of-range index',
        () async {
      SharedPreferences.setMockInitialValues({
        kSelectedAiMascotStyleKey: 99,
      });
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      );
      addTearDown(container.dispose);

      expect(container.read(mascotStyleProvider), AiMascotStyle.classic);

      await container
          .read(mascotStyleProvider.notifier)
          .setStyle(AiMascotStyle.astral);

      expect(container.read(mascotStyleProvider), AiMascotStyle.astral);
      expect(
        prefs.getInt(kSelectedAiMascotStyleKey),
        AiMascotStyle.astral.index,
      );
    });
  });
}
