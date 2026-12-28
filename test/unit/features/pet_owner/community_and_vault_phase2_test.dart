import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/core/error/failures.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post.dart';
import 'package:petconnect_ai/features/pet_owner/domain/repositories/community_repository.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/community_providers.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/nearby_companions_provider.dart';
import 'package:petconnect_ai/features/storage/domain/entities/pet_document.dart';
import 'package:petconnect_ai/features/storage/domain/repositories/storage_repository.dart';
import 'package:petconnect_ai/features/storage/domain/usecases/storage_usecases.dart';

class MockCommunityRepository extends Mock implements CommunityRepository {}

class MockStorageRepository extends Mock implements StorageRepository {}

void main() {
  group('CommunityPost & communityPostsProvider', () {
    test('fromJson handles variant profiles, media_urls, and bad fields safely', () {
      final post = CommunityPost.fromJson(const {
        'id': 'post-1',
        'author_id': 'user-9',
        'caption': 'Morning walk',
        'body': 'Sunny day at the park',
        'media_urls': ['https://example.com/dog.jpg'],
        'profiles': [
          {'full_name': '  Asha  ', 'avatar_url': 'https://example.com/a.jpg'},
        ],
        'likes_count': '7',
        'created_at': 'not-a-date',
        'tags': ['walk', 42],
      });

      expect(post.id, 'post-1');
      expect(post.userId, 'user-9');
      expect(post.title, 'Morning walk');
      expect(post.content, 'Sunny day at the park');
      expect(post.imageUrl, 'https://example.com/dog.jpg');
      expect(post.authorName, 'Asha');
      expect(post.likesCount, 7);
      expect(post.tags, ['walk', '42']);
    });

    test('communityPostsProvider surfaces failures instead of empty list', () async {
      final repo = MockCommunityRepository();
      when(
        () => repo.getCommunityPosts(
          category: null,
          forceRefresh: false,
        ),
      ).thenAnswer((_) async => const Left(ServerFailure('RLS denied')));

      final container = ProviderContainer(
        overrides: [communityRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await expectLater(
        container.read(communityPostsProvider(null).future),
        throwsA(isA<Exception>()),
      );
    });
  });

  group('NearbyCompanion', () {
    test('formats honest distance and city labels without faking Nearby', () {
      const close = NearbyCompanion(
        ownerId: 'u2',
        ownerName: 'Ravi',
        role: 'pet_owner',
        petSpecies: 'dog',
        distanceKm: 0.4,
        matchType: 'gps_radius',
      );
      const mid = NearbyCompanion(
        ownerId: 'u3',
        ownerName: 'Maya',
        role: 'pet_owner',
        petSpecies: 'cat',
        distanceKm: 3.2,
        matchType: 'gps_radius',
      );
      const city = NearbyCompanion(
        ownerId: 'u4',
        ownerName: 'Dev',
        role: 'pet_owner',
        petSpecies: 'dog',
        city: 'Kochi',
        matchType: 'same_city',
      );

      expect(close.honestLocationLabel, 'dog • < 1 km away');
      expect(mid.honestLocationLabel, 'cat • 3.2 km away');
      expect(city.honestLocationLabel, 'dog • Kochi');
    });
  });

  group('DocumentCategory & DeletePetDocument', () {
    test('normalizes legacy categories, MIME types, buckets, and extensions', () {
      expect(
        DocumentCategory.matchesFilterChip('Vaccination Certificate', 'Vaccinations'),
        isTrue,
      );
      expect(
        DocumentCategory.matchesFilterChip('Insurance Policy', 'Insurances'),
        isTrue,
      );
      expect(
        DocumentCategory.matchesFilterChip('Treatment Plan', 'Treatment Plans'),
        isTrue,
      );
      expect(
        DocumentCategory.bucketFor('Vaccination Certificate'),
        'vaccination-certificates',
      );
      expect(DocumentCategory.bucketFor('Prescription'), 'health-documents');
      expect(DocumentCategory.normalizeMime('image/jpg', 'a.jpg'), 'image/jpeg');
      expect(
        DocumentCategory.safeFileNameWithExtension(
          'Rabies Vaccine 2026',
          'application/pdf',
        ),
        'Rabies_Vaccine_2026.pdf',
      );
    });

    test('DeletePetDocument delegates and propagates failure', () async {
      final storageRepo = MockStorageRepository();
      when(
        () => storageRepo.deletePetDocument(
          documentId: 'doc-1',
          bucketId: 'health-documents',
          filePath: 'owner/pet/file.pdf',
        ),
      ).thenAnswer((_) async => const Left(ServerFailure('RLS blocked')));

      final useCase = DeletePetDocument(storageRepo);
      final res = await useCase(
        documentId: 'doc-1',
        bucketId: 'health-documents',
        filePath: 'owner/pet/file.pdf',
      );

      expect(res.isLeft(), isTrue);
    });
  });
}
