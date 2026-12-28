import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:petconnect_ai/core/providers/core_providers.dart';
import 'package:petconnect_ai/features/realtime/data/datasources/realtime_remote_datasource.dart';
import 'package:petconnect_ai/features/realtime/data/repositories/realtime_repository_impl.dart';
import 'package:petconnect_ai/features/realtime/domain/entities/direct_message.dart';
import 'package:petconnect_ai/features/realtime/domain/entities/user_notification.dart';
import 'package:petconnect_ai/features/realtime/domain/repositories/realtime_repository.dart';
import 'package:petconnect_ai/features/realtime/domain/usecases/realtime_usecases.dart';
import 'package:shared_preferences/shared_preferences.dart';

final realtimeRemoteDataSourceProvider = Provider<RealtimeRemoteDataSource>((
  ref,
) {
  return RealtimeRemoteDataSourceImpl(ref.watch(supabaseClientProvider));
});

final realtimeRepositoryProvider = Provider<RealtimeRepository>((ref) {
  return RealtimeRepositoryImpl(
    ref.watch(realtimeRemoteDataSourceProvider),
    ref.watch(supabaseClientProvider),
  );
});

// Use cases
final getDirectMessagesUseCaseProvider = Provider<GetDirectMessages>((ref) {
  return GetDirectMessages(ref.watch(realtimeRepositoryProvider));
});

final sendDirectMessageUseCaseProvider = Provider<SendDirectMessage>((ref) {
  return SendDirectMessage(ref.watch(realtimeRepositoryProvider));
});

final getUserNotificationsUseCaseProvider = Provider<GetUserNotifications>((
  ref,
) {
  return GetUserNotifications(ref.watch(realtimeRepositoryProvider));
});

final markNotificationReadUseCaseProvider = Provider<MarkNotificationRead>((
  ref,
) {
  return MarkNotificationRead(ref.watch(realtimeRepositoryProvider));
});

final markAllNotificationsReadUseCaseProvider =
    Provider<MarkAllNotificationsRead>((ref) {
      return MarkAllNotificationsRead(ref.watch(realtimeRepositoryProvider));
    });

// Direct Messages Providers
final directMessagesProvider =
    FutureProvider.family<List<DirectMessage>, String>((
      ref,
      otherUserId,
    ) async {
      final repo = ref.watch(realtimeRepositoryProvider);
      final result = await repo.getDirectMessages(otherUserId);
      return result.fold(
        (failure) => throw Exception(failure.message),
        (messages) => messages,
      );
    });

final liveDirectMessagesStreamProvider =
    StreamProvider.family<DirectMessage, String>((ref, otherUserId) {
      final repo = ref.watch(realtimeRepositoryProvider);
      return repo.subscribeToDirectMessages(otherUserId);
    });

// User Notifications Providers
final userNotificationsProvider =
    AsyncNotifierProvider<UserNotificationsNotifier, List<UserNotification>>(
      UserNotificationsNotifier.new,
    );

class UserNotificationsNotifier extends AsyncNotifier<List<UserNotification>> {
  String get _currentUserId =>
      ref.read(supabaseClientProvider).auth.currentUser?.id ?? '';

  String get _clearedKey => 'app_user_cleared_notif_ids_v2_$_currentUserId';
  String get _readKey => 'app_user_read_notif_ids_v2_$_currentUserId';

  @override
  Future<List<UserNotification>> build() async {
    // Reload and reset notifications when signed-in user changes.
    ref.watch(
      authStateChangesProvider.select((s) => s.valueOrNull?.session?.user.id),
    );
    final repo = ref.watch(realtimeRepositoryProvider);
    final result = await repo.getUserNotifications();
    return result.fold(
      (failure) => throw Exception(failure.message),
      (notifications) async {
        if (_currentUserId.isEmpty) return notifications;
        try {
          final prefs = await SharedPreferences.getInstance();
          final cleared = prefs.getStringList(_clearedKey)?.toSet() ?? {};
          final readIds = prefs.getStringList(_readKey)?.toSet() ?? {};

          return notifications
              .where((n) => !cleared.contains(n.id))
              .map((n) => readIds.contains(n.id)
                  ? UserNotification(
                      id: n.id,
                      userId: n.userId,
                      title: n.title,
                      body: n.body,
                      notificationType: n.notificationType,
                      isRead: true,
                      payload: n.payload,
                      createdAt: n.createdAt,
                    )
                  : n)
              .toList();
        } catch (_) {
          return notifications;
        }
      },
    );
  }

  Future<void> refreshNotifications() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() async {
      final repo = ref.read(realtimeRepositoryProvider);
      final result = await repo.getUserNotifications();
      return result.fold(
        (failure) => throw Exception(failure.message),
        (notifications) async {
          if (_currentUserId.isEmpty) return notifications;
          try {
            final prefs = await SharedPreferences.getInstance();
            final cleared = prefs.getStringList(_clearedKey)?.toSet() ?? {};
            final readIds = prefs.getStringList(_readKey)?.toSet() ?? {};

            return notifications
                .where((n) => !cleared.contains(n.id))
                .map((n) => readIds.contains(n.id)
                    ? UserNotification(
                        id: n.id,
                        userId: n.userId,
                        title: n.title,
                        body: n.body,
                        notificationType: n.notificationType,
                        isRead: true,
                        payload: n.payload,
                        createdAt: n.createdAt,
                      )
                    : n)
                .toList();
          } catch (_) {
            return notifications;
          }
        },
      );
    });
  }

  void addLiveNotification(UserNotification notification) {
    final currentUserId = _currentUserId;
    if (currentUserId.isEmpty || notification.userId != currentUserId) {
      return;
    }
    state.whenData((currentList) {
      if (!currentList.any((n) => n.id == notification.id)) {
        state = AsyncValue.data([notification, ...currentList]);
      }
    });
  }

  Future<void> markRead(String notificationId) async {
    final previous = state.valueOrNull;
    // 1. Immediate optimistic UI state update
    if (previous != null) {
      final updated = previous.map((n) {
        if (n.id == notificationId) {
          return UserNotification(
            id: n.id,
            userId: n.userId,
            title: n.title,
            body: n.body,
            notificationType: n.notificationType,
            isRead: true,
            payload: n.payload,
            createdAt: n.createdAt,
          );
        }
        return n;
      }).toList();
      state = AsyncValue.data(updated);
    }

    // 2. Persist read status locally scoped by userId
    if (_currentUserId.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final readIds = prefs.getStringList(_readKey) ?? [];
        if (!readIds.contains(notificationId)) {
          readIds.add(notificationId);
          await prefs.setStringList(_readKey, readIds);
        }
      } catch (_) {}
    }

    // 3. Sync to backend and revert on failure
    final repo = ref.read(realtimeRepositoryProvider);
    final result = await repo.markNotificationRead(notificationId);
    result.fold((_) {
      if (previous != null) state = AsyncValue.data(previous);
    }, (_) {});
  }

  Future<int> markAllRead() async {
    final currentList = state.valueOrNull ?? const <UserNotification>[];

    // 1. Immediate optimistic UI state update
    if (currentList.isNotEmpty) {
      final updated = currentList
          .map(
            (n) => UserNotification(
              id: n.id,
              userId: n.userId,
              title: n.title,
              body: n.body,
              notificationType: n.notificationType,
              isRead: true,
              payload: n.payload,
              createdAt: n.createdAt,
            ),
          )
          .toList();
      state = AsyncValue.data(updated);
    }

    // 2. Persist read status locally (properly awaited, user-scoped)
    if (_currentUserId.isNotEmpty && currentList.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final readIds = prefs.getStringList(_readKey) ?? [];
        for (final n in currentList) {
          if (!readIds.contains(n.id)) {
            readIds.add(n.id);
          }
        }
        await prefs.setStringList(_readKey, readIds);
      } catch (_) {}
    }

    // 3. Sync to backend and return actual updated count
    final repo = ref.read(realtimeRepositoryProvider);
    final result = await repo.markAllNotificationsRead();
    return result.fold(
      (_) {
        if (currentList.isNotEmpty) state = AsyncValue.data(currentList);
        return 0;
      },
      (count) => count,
    );
  }

  Future<void> deleteNotification(String notificationId) async {
    final previous = state.valueOrNull;
    if (_currentUserId.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final cleared = prefs.getStringList(_clearedKey) ?? [];
        if (!cleared.contains(notificationId)) {
          cleared.add(notificationId);
          await prefs.setStringList(_clearedKey, cleared);
        }
      } catch (_) {}
    }

    // Optimistically update UI
    if (previous != null) {
      final updated = previous.where((n) => n.id != notificationId).toList();
      state = AsyncValue.data(updated);
    }
    final repo = ref.read(realtimeRepositoryProvider);
    final result = await repo.deleteNotification(notificationId);
    result.fold((_) {
      if (previous != null) state = AsyncValue.data(previous);
    }, (_) {});
  }

  Future<void> clearAll() async {
    final currentList = state.valueOrNull ?? const <UserNotification>[];
    if (_currentUserId.isNotEmpty && currentList.isNotEmpty) {
      try {
        final prefs = await SharedPreferences.getInstance();
        final cleared = prefs.getStringList(_clearedKey) ?? [];
        for (final n in currentList) {
          if (!cleared.contains(n.id)) {
            cleared.add(n.id);
          }
        }
        await prefs.setStringList(_clearedKey, cleared);
      } catch (_) {}
    }

    state = const AsyncValue.data([]);
    final repo = ref.read(realtimeRepositoryProvider);
    final result = await repo.deleteAllNotifications();
    result.fold((_) {
      if (currentList.isNotEmpty) state = AsyncValue.data(currentList);
    }, (_) {});
  }
}

final liveUserNotificationsStreamProvider = StreamProvider<UserNotification>((
  ref,
) {
  ref.watch(sessionEpochProvider);
  final userId = ref.watch(currentUserIdProvider);
  if (userId == null) {
    return const Stream<UserNotification>.empty();
  }
  final repo = ref.watch(realtimeRepositoryProvider);
  return repo.subscribeToNotifications();
});

final unreadNotificationsCountProvider = Provider<int>((ref) {
  final asyncNotifications = ref.watch(userNotificationsProvider);
  return asyncNotifications.maybeWhen(
    data: (notifications) => notifications.where((n) => !n.isRead).length,
    orElse: () => 0,
  );
});
