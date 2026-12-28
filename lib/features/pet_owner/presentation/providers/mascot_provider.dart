import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';

/// SharedPreferences key storing the selected AI companion index.
const String kSelectedAiMascotStyleKey = 'selected_ai_mascot_style';

/// Riverpod notifier owning the active [AiMascotStyle], backed synchronously
/// by [sharedPreferencesProvider] so the chosen 3D companion renders without
/// an initial flash.
class MascotStyleNotifier extends Notifier<AiMascotStyle> {
  @override
  AiMascotStyle build() {
    try {
      final prefs = ref.watch(sharedPreferencesProvider);
      final savedIndex = prefs.getInt(kSelectedAiMascotStyleKey) ?? 0;
      if (savedIndex >= 0 && savedIndex < AiMascotStyle.values.length) {
        final style = AiMascotStyle.values[savedIndex];
        MascotChangeNotifier.instance.currentStyle = style;
        return style;
      }
    } catch (e) {
      debugPrint('MascotStyleNotifier fallback to default: $e');
    }
    return AiMascotStyle.classic;
  }

  Future<void> setStyle(AiMascotStyle style) async {
    state = style;
    MascotChangeNotifier.instance.notifyStyleChanged(style);
    try {
      final prefs = ref.read(sharedPreferencesProvider);
      await prefs.setInt(kSelectedAiMascotStyleKey, style.index);
    } catch (e) {
      debugPrint('Failed to persist mascot style: $e');
    }
  }
}

final mascotStyleProvider =
    NotifierProvider<MascotStyleNotifier, AiMascotStyle>(
  MascotStyleNotifier.new,
);
