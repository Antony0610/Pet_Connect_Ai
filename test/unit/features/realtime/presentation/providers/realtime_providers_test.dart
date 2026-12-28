import 'package:dartz/dartz.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/realtime/domain/entities/direct_message.dart';
import 'package:petconnect_ai/features/realtime/domain/entities/user_notification.dart';
import 'package:petconnect_ai/features/realtime/domain/repositories/realtime_repository.dart';
import 'package:petconnect_ai/features/realtime/presentation/providers/realtime_providers.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class MockRealtimeRepository extends Mock implements RealtimeRepository {}

class MockSupabaseClient extends Mock implements SupabaseClient {}

class MockGoTrueClient extends Mock implements GoTrueClient {}

void main() {
  late MockRealtimeRepository mockRepo;
  late MockSupabaseClient mockClient;
  late MockGoTrueClient mockAuth;

  final now = DateTime(2026, 8, 13);

  const tUser = User(
    id: 'user-1',
    appMetadata: {},
    userMetadata: {},
    aud: 'authenticated',
    createdAt: '2026-08-13T00:00:00Z',
  );

  final tMessage = DirectMessage(
    id: 'msg-1',
    senderId: 'user-1',
    receiverId: 'user-2',
    messageText: 'Hello!',
    createdAt: now,
  );

  final tNotification = UserNotification(
    id: 'notif-1',
    userId: 'user-1',
    title: 'Reminder',
    body: 'Vaccination due tomorrow',
    createdAt: now,
  );

  final tNotification2 = UserNotification(
    id: 'notif-2',
    userId: 'user-1',
    title: 'Sighting',
    body: 'Pet spotted nearby',
    isRead: false,
    createdAt: now,
  );

  final tOtherUserNotification = UserNotification(
    id: 'notif-other',
    userId: 'user-2',
    title: 'Private',
    body: 'Should not appear for user-1',
    isRead: false,
    createdAt: now,
  );

  setUp(() {
    mockRepo = MockRealtimeRepository();
    mockClient = MockSupabaseClient();
    mockAuth = MockGoTrueClient();
    when(() => mockClient.auth).thenReturn(mockAuth);
    when(() => mockAuth.currentUser).thenReturn(tUser);
    when(
      () => mockAuth.onAuthStateChange,
    ).thenAnswer((_) => const Stream.empty());
  });

  ProviderContainer makeContainer({String? userId = 'user-1'}) {
    return ProviderContainer(
      overrides: [
        realtimeRepositoryProvider.overrideWithValue(mockRepo),
        supabaseClientProvider.overrideWithValue(mockClient),
        currentUserIdProvider.overrideWithValue(userId),
      ],
    );
  }

  group('Realtime Providers Unit Tests', () {
    test('directMessagesProvider loads past messages', () async {
      when(
        () => mockRepo.getDirectMessages('user-2'),
      ).thenAnswer((_) async => Right([tMessage]));

      final container = makeContainer();
      final messages = await container.read(
        directMessagesProvider('user-2').future,
      );

      expect(messages, [tMessage]);
      verify(() => mockRepo.getDirectMessages('user-2')).called(1);
    });

    test(
      'userNotificationsProvider loads notifications and computes unread count',
      () async {
        when(
          () => mockRepo.getUserNotifications(),
        ).thenAnswer((_) async => Right([tNotification, tNotification2]));

        final container = makeContainer();
        final notifs = await container.read(userNotificationsProvider.future);

        expect(notifs.length, 2);
        verify(() => mockRepo.getUserNotifications()).called(1);

        final unreadCount = container.read(unreadNotificationsCountProvider);
        expect(unreadCount, 2);
      },
    );

    test(
      'UserNotificationsNotifier markAllRead updates state and unread count',
      () async {
        when(
          () => mockRepo.getUserNotifications(),
        ).thenAnswer((_) async => Right([tNotification, tNotification2]));
        when(
          () => mockRepo.markAllNotificationsRead(),
        ).thenAnswer((_) async => const Right(2));

        final container = makeContainer();
        await container.read(userNotificationsProvider.future);

        final count = await container
            .read(userNotificationsProvider.notifier)
            .markAllRead();

        expect(count, 2);
        final unreadCount = container.read(unreadNotificationsCountProvider);
        expect(unreadCount, 0);
      },
    );

    test(
      'UserNotificationsNotifier addLiveNotification prepends without duplicating and filters other users',
      () async {
        when(
          () => mockRepo.getUserNotifications(),
        ).thenAnswer((_) async => Right([tNotification]));

        final container = makeContainer();
        await container.read(userNotificationsProvider.future);

        final notifier = container.read(userNotificationsProvider.notifier);
        notifier.addLiveNotification(tNotification2);
        notifier.addLiveNotification(tNotification2); // duplicate ignored
        notifier.addLiveNotification(
          tOtherUserNotification,
        ); // wrong user ignored

        final notifs = container.read(userNotificationsProvider).value;
        expect(notifs?.length, 2);
        expect(notifs?.first.id, 'notif-2');
      },
    );

    test('liveUserNotificationsStreamProvider emits live stream', () async {
      when(
        () => mockRepo.subscribeToNotifications(),
      ).thenAnswer((_) => Stream.value(tNotification));

      final container = makeContainer();
      final value = await container.read(
        liveUserNotificationsStreamProvider.future,
      );

      expect(value, tNotification);
      verify(() => mockRepo.subscribeToNotifications()).called(1);
    });

    test(
      'liveUserNotificationsStreamProvider skips subscribe when signed out',
      () async {
        final container = makeContainer(userId: null);
        final sub = container.listen(
          liveUserNotificationsStreamProvider,
          (_, __) {},
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));
        verifyNever(() => mockRepo.subscribeToNotifications());
        sub.close();
      },
    );
  });
}
