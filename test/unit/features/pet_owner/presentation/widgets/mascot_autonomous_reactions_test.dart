import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/ai_mascot_companion.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_bottom_nav_bar.dart';

void main() {
  tearDown(() {
    MascotChangeNotifier.instance.isStudioOpen.value = false;
  });

  group('pickAutonomousMascotEmote', () {
    test('never repeats previous emote and respects tab-flavored weights', () {
      final rng = math.Random(42);
      final communityCounts = <MascotEmote, int>{};
      final collarCounts = <MascotEmote, int>{};

      var prevCommunity = MascotEmote.idle;
      var prevCollar = MascotEmote.idle;

      for (var i = 0; i < 400; i++) {
        final nextC = pickAutonomousMascotEmote(
          tab: OwnerTab.community,
          previous: prevCommunity,
          random: rng,
        );
        expect(nextC, isNot(equals(prevCommunity)));
        expect(nextC, isNot(equals(MascotEmote.idle)));
        communityCounts[nextC] = (communityCounts[nextC] ?? 0) + 1;
        prevCommunity = nextC;

        final nextK = pickAutonomousMascotEmote(
          tab: OwnerTab.collar,
          previous: prevCollar,
          random: rng,
        );
        expect(nextK, isNot(equals(prevCollar)));
        expect(nextK, isNot(equals(MascotEmote.idle)));
        collarCounts[nextK] = (collarCounts[nextK] ?? 0) + 1;
        prevCollar = nextK;
      }

      // Collar favors spin360 much more heavily than Community.
      expect(
        collarCounts[MascotEmote.spin360] ?? 0,
        greaterThan(communityCounts[MascotEmote.spin360] ?? 0),
      );
      // Community favors wave/peek combined well above spin360.
      final communityWarm =
          (communityCounts[MascotEmote.wave] ?? 0) +
          (communityCounts[MascotEmote.peek] ?? 0);
      expect(communityWarm, greaterThan(250));
    });
  });

  group('MascotOrb3D autonomous reactions & pause gates', () {
    testWidgets(
      'plays initial wave at 4s then jittered 10-18s emotes with no back-to-back repeats',
      (tester) async {
        final played = <MascotEmote>[];

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Center(
                child: MascotOrb3D(
                  style: AiMascotStyle.classic,
                  size: 64,
                  autonomousEmotes: true,
                  autonomousEmoteTab: OwnerTab.home,
                  onEmotePlayed: played.add,
                ),
              ),
            ),
          ),
        );

        // Before 4s nothing has fired.
        await tester.pump(const Duration(seconds: 3));
        expect(played, isEmpty);

        // At 4s initial greeting wave plays.
        await tester.pump(const Duration(seconds: 2));
        expect(played, [MascotEmote.wave]);

        // Advance through ~60s in 1s slices so jittered timers fire cleanly.
        for (var i = 0; i < 60; i++) {
          await tester.pump(const Duration(seconds: 1));
        }

        expect(played.length, greaterThanOrEqualTo(4));
        for (var i = 1; i < played.length; i++) {
          expect(played[i], isNot(equals(played[i - 1])));
        }
      },
    );

    testWidgets('pauses under TickerMode(false)', (tester) async {
      final played = <MascotEmote>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TickerMode(
              enabled: false,
              child: MascotOrb3D(
                style: AiMascotStyle.cat,
                size: 64,
                autonomousEmotes: true,
                onEmotePlayed: played.add,
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(seconds: 25));
      expect(played, isEmpty);
    });

    testWidgets('pauses when Studio is open and resumes when closed', (
      tester,
    ) async {
      final played = <MascotEmote>[];
      MascotChangeNotifier.instance.isStudioOpen.value = true;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MascotOrb3D(
              style: AiMascotStyle.dog,
              size: 64,
              autonomousEmotes: true,
              onEmotePlayed: played.add,
            ),
          ),
        ),
      );

      await tester.pump(const Duration(seconds: 25));
      expect(played, isEmpty);

      MascotChangeNotifier.instance.isStudioOpen.value = false;
      await tester.pump();
      await tester.pump(const Duration(seconds: 5));
      expect(played, [MascotEmote.wave]);
    });

    testWidgets('pauses when reduced motion is enabled', (tester) async {
      final played = <MascotEmote>[];

      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: Scaffold(
              body: MascotOrb3D(
                style: AiMascotStyle.astral,
                size: 64,
                autonomousEmotes: true,
                onEmotePlayed: played.add,
              ),
            ),
          ),
        ),
      );

      await tester.pump(const Duration(seconds: 25));
      expect(played, isEmpty);
    });

    testWidgets('pauses on AppLifecycleState.paused and cancels on dispose', (
      tester,
    ) async {
      final played = <MascotEmote>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MascotOrb3D(
              style: AiMascotStyle.classic,
              size: 64,
              autonomousEmotes: true,
              onEmotePlayed: played.add,
            ),
          ),
        ),
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 25));
      expect(played, isEmpty);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(seconds: 5));
      expect(played, [MascotEmote.wave]);

      // Unmount with active timer queued -> zero pending-timer leak assertion!
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 30));
    });
  });
}
