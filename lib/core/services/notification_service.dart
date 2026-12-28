import 'dart:async';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// App-wide **Notification Service**
///
/// Dispatches local OS notifications with non-colliding IDs and exposes a
/// tap-payload stream/callback so [App] can deep-link via `GoRouter`.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _tapPayloadController =
      StreamController<String>.broadcast();

  bool _initialized = false;
  int _nextId = 1000;

  /// Emits notification payload strings when the user taps a notification.
  Stream<String> get onNotificationTap => _tapPayloadController.stream;

  /// Generates a monotonic, non-colliding 31-bit notification ID.
  int nextNotificationId() {
    _nextId = (_nextId + 1) & 0x7fffffff;
    return _nextId == 0 ? 1 : _nextId;
  }

  Future<void> initialize({void Function(String payload)? onTap}) async {
    if (onTap != null) {
      _tapPayloadController.stream.listen(onTap);
    }
    if (_initialized) return;

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );
    const darwinSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: darwinSettings,
    );

    try {
      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (details) {
          final payload = details.payload;
          if (payload != null && payload.isNotEmpty) {
            _tapPayloadController.add(payload);
          }
        },
      );

      final androidImpl = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (androidImpl != null) {
        await androidImpl.requestNotificationsPermission();
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            'petconnect_urgent_channel',
            'Urgent Pet Alerts',
            description:
                'Critical geofence breach, lost pet sightings, and emergency alerts',
            importance: Importance.max,
            enableVibration: true,
            playSound: true,
          ),
        );
        await androidImpl.createNotificationChannel(
          const AndroidNotificationChannel(
            'petconnect_general_channel',
            'General Notifications',
            description:
                'Community activity, adoption inquiries, appointments, and care reminders',
            importance: Importance.high,
            enableVibration: true,
            playSound: true,
          ),
        );
      }
      _initialized = true;
    } catch (_) {
      // Gracefully continue in test/mock environments
    }
  }

  /// Dispatches an immediate high-priority notification to the system tray.
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String? payload,
    bool isUrgent = false,
  }) async {
    if (!_initialized) await initialize();

    final androidDetails = AndroidNotificationDetails(
      isUrgent ? 'petconnect_urgent_channel' : 'petconnect_general_channel',
      isUrgent ? 'Urgent Pet Alerts' : 'General Notifications',
      channelDescription: isUrgent
          ? 'Critical geofence breach and emergency health alerts'
          : 'Community activity, appointments, and care reminders',
      importance: isUrgent ? Importance.max : Importance.high,
      priority: isUrgent ? Priority.max : Priority.high,
      visibility: NotificationVisibility.private,
      showWhen: true,
      enableVibration: true,
      playSound: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
    );

    final details = NotificationDetails(
      android: androidDetails,
      iOS: iosDetails,
    );

    try {
      await _plugin.show(id, title, body, details, payload: payload);
    } catch (_) {}
  }

  Future<void> showCommunityLikeNotification({
    required String authorName,
    required String postTitle,
  }) async {
    await showNotification(
      id: nextNotificationId(),
      title: '❤️ New Like on your post',
      body: '$authorName liked "$postTitle"',
      payload: '/owner/community',
    );
  }

  Future<void> showCommunityCommentNotification({
    required String commenterName,
    required String commentSnippet,
  }) async {
    await showNotification(
      id: nextNotificationId(),
      title: '💬 New Reply from $commenterName',
      body: commentSnippet,
      payload: '/owner/community',
    );
  }

  Future<void> showGeofenceBreachAlarm({
    required String petName,
    required String zoneName,
  }) async {
    await showNotification(
      id: nextNotificationId(),
      title: '🚨 SAFE ZONE BREACH: $petName',
      body:
          '$petName has wandered outside $zoneName! Open live GPS radar to track.',
      payload: '/owner/collar/tracking',
      isUrgent: true,
    );
  }

  Future<void> showCareReminder({
    required String petName,
    required String reminderTitle,
  }) async {
    await showNotification(
      id: nextNotificationId(),
      title: '💊 Care Reminder for $petName',
      body: reminderTitle,
      payload: '/owner/health',
    );
  }
}
