import 'dart:async';

import 'package:petconnect_ai/core/error/exceptions.dart';
import 'package:petconnect_ai/features/realtime/data/models/direct_message_model.dart';
import 'package:petconnect_ai/features/realtime/data/models/user_notification_model.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide AuthException;

abstract class RealtimeRemoteDataSource {
  Future<List<DirectMessageModel>> getDirectMessages(
    String currentUserId,
    String otherUserId,
  );

  Future<DirectMessageModel> sendDirectMessage(DirectMessageModel model);

  Future<void> markDirectMessagesAsRead(
    String currentUserId,
    String otherUserId,
  );

  Stream<DirectMessageModel> subscribeToDirectMessages(
    String currentUserId,
    String otherUserId,
  );

  Future<List<UserNotificationModel>> getUserNotifications(String userId);

  Stream<UserNotificationModel> subscribeToNotifications(String userId);

  Future<void> markNotificationRead(String notificationId);

  Future<int> markAllNotificationsRead();

  Future<void> deleteNotification(String notificationId);

  Future<void> deleteAllNotifications(String userId);
}

class RealtimeRemoteDataSourceImpl implements RealtimeRemoteDataSource {
  const RealtimeRemoteDataSourceImpl(this._client);

  final SupabaseClient _client;

  static final RegExp _uuidPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  @override
  Future<List<DirectMessageModel>> getDirectMessages(
    String currentUserId,
    String otherUserId,
  ) async {
    if (!_uuidPattern.hasMatch(currentUserId) ||
        !_uuidPattern.hasMatch(otherUserId)) {
      throw const ServerException('Invalid conversation participant ID');
    }
    try {
      final response = await _client
          .from('direct_messages')
          .select()
          .or('sender_id.eq.$currentUserId,receiver_id.eq.$currentUserId')
          .order('created_at', ascending: true);

      final allMsgs = (response as List)
          .map(
            (json) => DirectMessageModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();

      if (allMsgs.isEmpty) return const [];
      return allMsgs.where((m) {
        return (m.senderId == currentUserId && m.receiverId == otherUserId) ||
            (m.senderId == otherUserId && m.receiverId == currentUserId);
      }).toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to fetch direct messages: $e');
    }
  }

  @override
  Future<void> markDirectMessagesAsRead(
    String currentUserId,
    String otherUserId,
  ) async {
    try {
      await _client
          .from('direct_messages')
          .update({'is_read': true})
          .eq('sender_id', otherUserId)
          .eq('receiver_id', currentUserId)
          .eq('is_read', false);
    } catch (_) {}
  }

  @override
  Future<DirectMessageModel> sendDirectMessage(DirectMessageModel model) async {
    try {
      final response = await _client
          .from('direct_messages')
          .insert(model.toJson())
          .select()
          .single();

      return DirectMessageModel.fromJson(response);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to send direct message: $e');
    }
  }

  @override
  Stream<DirectMessageModel> subscribeToDirectMessages(
    String currentUserId,
    String otherUserId,
  ) {
    final controller = StreamController<DirectMessageModel>.broadcast();

    final channel = _client
        .channel('public:direct_messages:$currentUserId:$otherUserId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'direct_messages',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'receiver_id',
            value: currentUserId,
          ),
          callback: (payload) {
            final newRecord = payload.newRecord;
            final senderId = newRecord['sender_id'] as String?;
            final receiverId = newRecord['receiver_id'] as String?;

            if (senderId == otherUserId && receiverId == currentUserId) {
              controller.add(DirectMessageModel.fromJson(newRecord));
            }
          },
        )
        .subscribe();

    controller.onCancel = () {
      _client.removeChannel(channel);
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<List<UserNotificationModel>> getUserNotifications(
    String userId,
  ) async {
    try {
      final response = await _client
          .from('user_notifications')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false)
          .limit(100);

      return (response as List)
          .map(
            (json) =>
                UserNotificationModel.fromJson(json as Map<String, dynamic>),
          )
          .toList();
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to fetch user notifications: $e');
    }
  }

  @override
  Stream<UserNotificationModel> subscribeToNotifications(String userId) {
    final controller = StreamController<UserNotificationModel>.broadcast();

    if (userId.isEmpty) {
      return controller.stream;
    }

    final channel = _client
        .channel('public:user_notifications:$userId')
        .onPostgresChanges(
          event: PostgresChangeEvent.insert,
          schema: 'public',
          table: 'user_notifications',
          filter: PostgresChangeFilter(
            type: PostgresChangeFilterType.eq,
            column: 'user_id',
            value: userId,
          ),
          callback: (payload) {
            final rec = payload.newRecord;
            final targetUserId = rec['user_id'] as String?;
            if (targetUserId != null && targetUserId == userId) {
              controller.add(UserNotificationModel.fromJson(rec));
            }
          },
        )
        .subscribe();

    controller.onCancel = () {
      _client.removeChannel(channel);
      controller.close();
    };

    return controller.stream;
  }

  @override
  Future<void> markNotificationRead(String notificationId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const AuthException('User not authenticated');
    }
    try {
      await _client
          .from('user_notifications')
          .update({'is_read': true})
          .eq('id', notificationId)
          .eq('user_id', userId);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to mark notification as read: $e');
    }
  }

  @override
  Future<int> markAllNotificationsRead() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const AuthException('User not authenticated');
    }
    try {
      final updated = await _client
          .from('user_notifications')
          .update({'is_read': true})
          .eq('user_id', userId)
          .eq('is_read', false)
          .select('id');
      return (updated as List).length;
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to mark all notifications as read: $e');
    }
  }

  @override
  Future<void> deleteNotification(String notificationId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null || userId.isEmpty) {
      throw const AuthException('User not authenticated');
    }
    try {
      await _client
          .from('user_notifications')
          .delete()
          .eq('id', notificationId)
          .eq('user_id', userId);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to delete notification: $e');
    }
  }

  @override
  Future<void> deleteAllNotifications(String userId) async {
    try {
      await _client
          .from('user_notifications')
          .delete()
          .eq('user_id', userId);
    } on PostgrestException catch (e) {
      throw ServerException(
        e.message,
        statusCode: int.tryParse(e.code ?? '500'),
      );
    } catch (e) {
      throw ServerException('Failed to clear notifications: $e');
    }
  }
}
