import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/pet_owner/data/repositories/community_repository_impl.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post.dart';
import 'package:petconnect_ai/features/pet_owner/domain/repositories/community_repository.dart';

final communityRepositoryProvider = Provider<CommunityRepository>((ref) {
  final supabase = ref.watch(supabaseClientProvider);
  return CommunityRepositoryImpl(supabase);
});

final selectedCommunityCategoryProvider = StateProvider<String>(
  (ref) => 'All Topics',
);

/// Bumped on manual pull-to-refresh so the 2-minute repository cache is
/// bypassed cleanly without permanently disabling caching on tab switches.
final communityRefreshTickProvider = StateProvider<int>((ref) => 0);

/// Tracks the last [communityRefreshTickProvider] consumed per category so
/// pull-to-refresh bypasses the 2-minute cache exactly once per trigger.
final _communityConsumedTicksProvider = Provider<Map<String, int>>((ref) {
  ref.watch(sessionEpochProvider);
  return <String, int>{};
});

final communityPostsProvider =
    FutureProvider.family<List<CommunityPost>, String?>((ref, category) async {
      ref.watch(sessionEpochProvider);
      final refreshTick = ref.watch(communityRefreshTickProvider);
      final consumedTicks = ref.read(_communityConsumedTicksProvider);
      final key = category ?? 'All';
      final prevTick = consumedTicks[key] ?? 0;
      final forceRefresh = refreshTick > prevTick;
      consumedTicks[key] = refreshTick;
      final repo = ref.watch(communityRepositoryProvider);
      final result = await repo.getCommunityPosts(
        category: category,
        forceRefresh: forceRefresh,
      );
      return result.fold(
        (failure) => throw Exception(failure.message),
        (posts) => posts,
      );
    });
