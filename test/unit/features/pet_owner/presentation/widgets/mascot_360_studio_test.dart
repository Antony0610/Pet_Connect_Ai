import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('MascotEmote metadata', () {
    test('defines all 4 studio emotes with non-zero durations and labels', () {
      const studioEmotes = [
        MascotEmote.wave,
        MascotEmote.spin360,
        MascotEmote.celebrate,
        MascotEmote.peek,
      ];

      expect(studioEmotes.length, 4);
      for (final emote in studioEmotes) {
        expect(emote.label.isNotEmpty, isTrue);
        expect(emote.duration, greaterThan(Duration.zero));
      }
      expect(MascotEmote.idle.duration, Duration.zero);
    });
  });

  group('Mascot Studio single-page modal', () {
    Future<void> pumpStudioAt(WidgetTester tester, Size viewport) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      tester.view.physicalSize = viewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      AiMascotStyle? selectedStyle;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => showAiMascotSwitcherModal(
                    context,
                    currentStyle: AiMascotStyle.classic,
                    onSelect: (style) => selectedStyle = style,
                  ),
                  child: const Text('Open Studio'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Studio'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 450));

      expect(find.text('Choose your 3D guide'), findsOneWidget);
      for (final style in AiMascotStyle.values) {
        expect(find.text(style.shortName), findsOneWidget);
      }
      for (final label in ['Wave', '360°', 'Celebrate', 'Peek']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text('Use Aero Bot'), findsOneWidget);
      expect(tester.takeException(), isNull);

      final scrollables = find.byType(SingleChildScrollView);
      if (scrollables.evaluate().isNotEmpty) {
        final scrollableState = tester.state<ScrollableState>(
          find
              .descendant(
                of: scrollables.first,
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(scrollableState.position.maxScrollExtent, 0.0);
      }

      // Select Pup, trigger 360° emote, and confirm selection callback fires.
      await tester.tap(find.text('Pup'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(find.text('Use Pup Companion'), findsOneWidget);

      await tester.tap(find.text('360°'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.text('Use Pup Companion'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      expect(selectedStyle, AiMascotStyle.dog);
    }

    testWidgets('fits on one page without scrolling at 360x780', (
      tester,
    ) async {
      await pumpStudioAt(tester, const Size(360, 780));
    });

    testWidgets('fits on one page without scrolling at 800x1280 tablet', (
      tester,
    ) async {
      await pumpStudioAt(tester, const Size(800, 1280));
    });
  });

  group('MascotOrb3D 360° drag and reduced motion', () {
    testWidgets('survives horizontal drag past 360 degrees with inertia', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: Center(
              child: MascotOrb3D(
                style: AiMascotStyle.cat,
                size: 120,
                interactiveTilt: true,
                allowSpin360: true,
              ),
            ),
          ),
        ),
      );

      final orb = find.byType(MascotOrb3D);
      await tester.fling(orb, const Offset(420, 0), 900);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pump(const Duration(milliseconds: 450));
      await tester.fling(orb, const Offset(-520, 0), 1100);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

      expect(tester.takeException(), isNull);
    });

    testWidgets('renders cleanly with MediaQuery disableAnimations = true', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
          child: const MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: Scaffold(
                body: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MascotOrb3D(
                        style: AiMascotStyle.astral,
                        size: 96,
                        allowSpin360: true,
                        emote: MascotEmote.celebrate,
                        emoteTrigger: 1,
                      ),
                      SculptedMascotAvatar(size: 28),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      await tester.drag(find.byType(MascotOrb3D), const Offset(200, 0));
      await tester.pump(const Duration(milliseconds: 100));

      expect(tester.takeException(), isNull);
    });
  });
}
