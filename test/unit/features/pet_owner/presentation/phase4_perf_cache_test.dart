import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post.dart';
import 'package:petconnect_ai/features/pet_owner/domain/repositories/community_repository.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/community_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/widgets/owner_app_bar.dart';
import 'package:petconnect_ai/router/route_transitions.dart';
import 'package:petconnect_ai/shared/widgets/cards/glass_card.dart';

class _MockCommunityRepository extends Mock implements CommunityRepository {}

void main() {
  group('Phase 4 performance & cache fixes', () {
    test(
      'communityPostsProvider forces refresh only once per refreshTick bump',
      () async {
        final mockRepo = _MockCommunityRepository();
        final calls = <bool>[];
        when(
          () => mockRepo.getCommunityPosts(
            category: any(named: 'category'),
            limit: any(named: 'limit'),
            forceRefresh: any(named: 'forceRefresh'),
          ),
        ).thenAnswer((invocation) async {
          calls.add(invocation.namedArguments[#forceRefresh] as bool);
          return const Right(<CommunityPost>[]);
        });

        final container = ProviderContainer(
          overrides: [
            communityRepositoryProvider.overrideWithValue(mockRepo),
          ],
        );
        addTearDown(container.dispose);

        // 1. Initial read uses repository cache (forceRefresh: false).
        await container.read(communityPostsProvider(null).future);
        expect(calls, [false]);

        // 2. Pull-to-refresh bumps tick -> bypasses cache once.
        container.read(communityRefreshTickProvider.notifier).state++;
        await container.read(communityPostsProvider(null).future);
        expect(calls, [false, true]);

        // 3. Subsequent invalidation without tick bump reuses cache again.
        container.invalidate(communityPostsProvider(null));
        await container.read(communityPostsProvider(null).future);
        expect(calls, [false, true, false]);

        // 4. Switching session epoch resets consumed ticks cleanly.
        container.read(sessionEpochProvider.notifier).state++;
        await container.read(communityPostsProvider(null).future);
        expect(calls, [false, true, false, true]);
      },
    );

    testWidgets('GlassCard renders without BackdropFilter', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GlassCard(child: Text('Fast card')),
          ),
        ),
      );

      expect(find.text('Fast card'), findsOneWidget);
      expect(find.byType(BackdropFilter), findsNothing);
    });

    testWidgets(
      'OwnerGlassAppBar omits BackdropFilter when reduced motion is enabled',
      (tester) async {
        await tester.pumpWidget(
          const MediaQuery(
            data: MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              home: Scaffold(
                appBar: OwnerGlassAppBar(title: Text('Community')),
                body: SizedBox.shrink(),
              ),
            ),
          ),
        );

        expect(find.text('Community'), findsOneWidget);
        expect(find.byType(BackdropFilter), findsNothing);
      },
    );

    test('route transitions use crisp <= 200ms forward durations', () {
      final fade = editorialFadePage<void>(
        key: const ValueKey('fade'),
        child: const SizedBox.shrink(),
      );
      final slide = editorialSlideFadePage<void>(
        key: const ValueKey('slide'),
        child: const SizedBox.shrink(),
      );

      expect(fade.transitionDuration.inMilliseconds, lessThanOrEqualTo(200));
      expect(fade.reverseTransitionDuration.inMilliseconds, lessThanOrEqualTo(160));
      expect(slide.transitionDuration.inMilliseconds, lessThanOrEqualTo(200));
      expect(slide.reverseTransitionDuration.inMilliseconds, lessThanOrEqualTo(160));
    });
  });
}
