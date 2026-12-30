import 'package:flutter_test/flutter_test.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/community_post_comment.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/pet.dart';
import 'package:petconnect_ai/features/pet_owner/domain/entities/vaccination.dart';
import 'package:petconnect_ai/features/pet_owner/domain/services/emergency_wallet_cache.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/providers/saved_bookmarks_provider.dart';
import 'package:petconnect_ai/features/pet_owner/presentation/screens/vaccination_overview_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('CommunityPostComment moderation & Vet Verified mapping', () {
    test('maps is_hidden, is_edited, is_flagged, and veterinarian role', () {
      final vetComment = CommunityPostComment.fromJson(const {
        'id': 'cm-1',
        'post_id': 'post-1',
        'user_id': 'vet-1',
        'content': 'Please visit a clinic if vomiting lasts over 24h.',
        'is_hidden': false,
        'is_edited': true,
        'is_flagged': false,
        'created_at': '2026-12-30T08:00:00Z',
        'profiles': {
          'full_name': 'Dr. Antony',
          'role': 'veterinarian',
        },
      });

      expect(vetComment.isVerifiedVet, isTrue);
      expect(vetComment.isEdited, isTrue);
      expect(vetComment.isHidden, isFalse);
      expect(vetComment.authorName, 'Dr. Antony');

      final hiddenByOwner = CommunityPostComment.fromJson(const {
        'id': 'cm-2',
        'post_id': 'post-1',
        'user_id': 'owner-2',
        'content': 'Spam link',
        'is_hidden': true,
        'is_edited': false,
        'is_flagged': true,
        'created_at': '2026-12-30T08:05:00Z',
        'profiles': {
          'full_name': 'Visitor',
          'role': 'pet_owner',
        },
      });

      expect(hiddenByOwner.isVerifiedVet, isFalse);
      expect(hiddenByOwner.isHidden, isTrue);
      expect(hiddenByOwner.isFlagged, isTrue);
    });
  });

  group('SavedBookmarksNotifier scoping & CommunityPost mapping', () {
    test('scopes storage key per user and builds deep-link route', () {
      expect(
        SavedBookmarksNotifier.storageKeyFor('user-a'),
        isNot(equals(SavedBookmarksNotifier.storageKeyFor('user-b'))),
      );
      expect(
        SavedBookmarksNotifier.storageKeyFor(null),
        'user_saved_bookmarks_v3_guest',
      );

      final post = CommunityPost(
        id: 'post-42',
        userId: 'user-a',
        category: 'Health',
        title: 'Tick prevention tips',
        content: 'Check behind ears after evening walks.',
        createdAt: DateTime(2026, 12, 30),
        authorName: 'Asha',
      );
      final bookmark = SavedBookmarkItem.fromCommunityPost(post);
      expect(bookmark.id, 'post:post-42');
      expect(bookmark.route, '/owner/community?postId=post-42');
      expect(bookmark.category, 'Community Discussion');
    });
  });

  group('EmergencyWalletCache offline card & phone privacy', () {
    test('redacts owner_phone when showPhoneOnEmergencyQr is false', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      const privatePet = Pet(
        id: 'pet-priv',
        ownerId: 'owner-1',
        name: 'Harly',
        species: 'dog',
        breed: 'German Shepherd',
        allergies: ['Chicken'],
        chronicConditions: ['Hip sensitivity'],
        showPhoneOnEmergencyQr: false,
      );

      await EmergencyWalletCache.save(
        prefs,
        userId: 'owner-1',
        pet: privatePet,
        emergencyUrl: 'https://petconnectai.vercel.app/emergency/pet-priv',
        ownerName: 'Antony',
        ownerPhone: '+919999900000',
      );

      final loadedPrivate = EmergencyWalletCache.load(
        prefs,
        userId: 'owner-1',
        petId: 'pet-priv',
      );
      expect(loadedPrivate, isNotNull);
      expect(loadedPrivate!.allergies, ['Chicken']);
      expect(loadedPrivate.ownerPhone, isNull);

      final publicPet = privatePet.copyWith(
        id: 'pet-pub',
        showPhoneOnEmergencyQr: true,
      );
      await EmergencyWalletCache.save(
        prefs,
        userId: 'owner-1',
        pet: publicPet,
        emergencyUrl: 'https://petconnectai.vercel.app/emergency/pet-pub',
        ownerName: 'Antony',
        ownerPhone: '+919999900000',
      );
      final loadedPublic = EmergencyWalletCache.load(
        prefs,
        userId: 'owner-1',
        petId: 'pet-pub',
      );
      expect(loadedPublic!.ownerPhone, '+919999900000');
    });
  });

  group('RabiesPassStatus countdown', () {
    final now = DateTime(2026, 12, 30);

    Vaccination makeVax({
      required String name,
      DateTime? administered,
      DateTime? nextDue,
    }) {
      return Vaccination(
        id: 'v-1',
        petId: 'p-1',
        vaccineName: name,
        administeredDate: administered ?? DateTime(2026, 1, 1),
        nextDueDate: nextDue,
        createdAt: now,
        updatedAt: now,
      );
    }

    test('returns null for non-rabies vaccines', () {
      expect(
        RabiesPassStatus.fromVaccination(
          makeVax(name: 'DHPP 5-in-1'),
          now: now,
        ),
        isNull,
      );
    });

    test('computes valid, expiring soon, expired, and estimated states', () {
      final valid = RabiesPassStatus.fromVaccination(
        makeVax(name: 'Rabies 3-Year', nextDue: DateTime(2027, 3, 30)),
        now: now,
      )!;
      expect(valid.isExpired, isFalse);
      expect(valid.isExpiringSoon, isFalse);
      expect(valid.daysRemaining, 90);
      expect(valid.label, contains('90d left'));

      final soon = RabiesPassStatus.fromVaccination(
        makeVax(name: 'Rabies Booster', nextDue: DateTime(2027, 1, 10)),
        now: now,
      )!;
      expect(soon.isExpiringSoon, isTrue);
      expect(soon.daysRemaining, 11);

      final expired = RabiesPassStatus.fromVaccination(
        makeVax(name: 'Rabies Core', nextDue: DateTime(2026, 12, 20)),
        now: now,
      )!;
      expect(expired.isExpired, isTrue);
      expect(expired.label, contains('10d ago'));

      final est = RabiesPassStatus.fromVaccination(
        makeVax(name: 'Rabies', administered: DateTime(2026, 6, 1)),
        now: now,
      )!;
      expect(est.isEstimated, isTrue);
      expect(est.label, startsWith('Est. '));
    });
  });
}
