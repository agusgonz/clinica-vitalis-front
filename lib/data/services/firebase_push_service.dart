import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';

import '../../core/time/clock.dart';
import '../../domain/models/app_notification.dart';
import '../local/database_helper.dart';
import '../local/notifications_dao.dart';

/// Formats a [DateTime] into a compact human-readable label for local inbox items.
String formatNotificationTimestamp(DateTime dt) {
  final day = dt.day.toString().padLeft(2, '0');
  final month = dt.month.toString().padLeft(2, '0');
  final year = dt.year.toString();
  final hour = dt.hour.toString().padLeft(2, '0');
  final minute = dt.minute.toString().padLeft(2, '0');
  return '$day/$month/$year $hour:$minute';
}

NotificationType _parseNotificationType(Map<String, dynamic> data) {
  final rawType = data['type']?.toString().trim().toLowerCase();
  switch (rawType) {
    case 'appointmentreminder':
    case 'appointment_reminder':
    case 'appointment':
      return NotificationType.appointmentReminder;
    case 'resultavailable':
    case 'result_available':
    case 'lab_result':
      return NotificationType.resultAvailable;
    case 'general':
      return NotificationType.general;
    default:
      if (data.containsKey('appointment_id') || data.containsKey('turno_id')) {
        return NotificationType.appointmentReminder;
      }
      return NotificationType.general;
  }
}

/// Parses an FCM [RemoteMessage] into a [CachedNotificationRecord] for SQLite persistence.
///
/// Supports both `notification` + `data` messages and `data`-only messages.
/// Returns `null` when both `notification` and `data` are empty.
CachedNotificationRecord? buildNotificationRecordFromRemoteMessage(
  RemoteMessage message, {
  Clock clock = Clock.system,
}) {
  final data = message.data;
  final notification = message.notification;
  if (data.isEmpty && notification == null) {
    return null;
  }

  final now = clock.now();
  final hasAppointmentRef =
      data.containsKey('appointment_id') || data.containsKey('turno_id');

  var title = (notification?.title ?? data['title'] ?? data['titulo'] ?? '')
      .toString()
      .trim();
  if (title.isEmpty) {
    title = hasAppointmentRef ? 'Actualización de Turno' : 'Clínica Vitalis';
  }

  var body =
      (notification?.body ??
              data['body'] ??
              data['message'] ??
              data['mensaje'] ??
              '')
          .toString()
          .trim();
  if (body.isEmpty) {
    body = hasAppointmentRef
        ? 'Tiene una actualización sobre su turno médico.'
        : 'Tiene una nueva notificación.';
  }

  final explicitId =
      (data['notification_id'] ?? data['id'] ?? message.messageId ?? '')
          .toString()
          .trim();
  final id = explicitId.isNotEmpty
      ? explicitId
      : 'fcm_${now.millisecondsSinceEpoch}_${Object.hash(title, body, data.length) & 0x7FFFFFFF}';

  return CachedNotificationRecord(
    id: id,
    title: title,
    message: body,
    dateLabel: formatNotificationTimestamp(now),
    type: _parseNotificationType(data).name,
    isRead: false,
    receivedAt: now,
  );
}

/// Persists a background FCM [RemoteMessage] into the local SQLite `notifications_inbox`.
///
/// When [notificationsDao] is omitted (the normal path inside the headless
/// background isolate), opens an isolated [DatabaseHelper] and closes it after
/// writing so SQLite handles do not leak.
Future<bool> persistBackgroundFcmMessage(
  RemoteMessage message, {
  NotificationsDao? notificationsDao,
  Clock clock = Clock.system,
}) async {
  final record = buildNotificationRecordFromRemoteMessage(
    message,
    clock: clock,
  );
  if (record == null) {
    return false;
  }

  DatabaseHelper? ownedHelper;
  try {
    final dao =
        notificationsDao ?? NotificationsDao(ownedHelper = DatabaseHelper());
    await dao.upsertAll([record]);
    return true;
  } catch (_) {
    return false;
  } finally {
    await ownedHelper?.close();
  }
}

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp();
    }
  } catch (_) {
    // Suppress Firebase init errors in non-native or already-initialized environments
  }

  await persistBackgroundFcmMessage(message);
}

/// Stateless decoupled service for Firebase Cloud Messaging (FCM).
///
/// Follows ADR-02 architecture: encapsulating native Firebase SDK calls
/// so no ViewModel or Widget imports `firebase_core` or `firebase_messaging`.
class FirebasePushService {
  FirebasePushService({
    FirebaseMessaging? messaging,
    Stream<RemoteMessage>? onMessageOverride,
    Stream<RemoteMessage>? onMessageOpenedAppOverride,
    Stream<String>? onTokenRefreshOverride,
  }) : _messaging = messaging,
       _onMessageOverride = onMessageOverride,
       _onMessageOpenedAppOverride = onMessageOpenedAppOverride,
       _onTokenRefreshOverride = onTokenRefreshOverride;

  FirebaseMessaging? _messaging;
  final Stream<RemoteMessage>? _onMessageOverride;
  final Stream<RemoteMessage>? _onMessageOpenedAppOverride;
  final Stream<String>? _onTokenRefreshOverride;
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized;

  FirebaseMessaging get _instance => _messaging ?? FirebaseMessaging.instance;

  /// Safely initializes Firebase and FCM within a try-catch block.
  ///
  /// Returns `true` if initialized successfully, or `false` when running
  /// in test environments or without native Google Play services.
  Future<bool> initialize({FirebaseMessaging? messagingOverride}) async {
    if (messagingOverride != null) {
      _messaging = messagingOverride;
    }

    try {
      if (_messaging == null) {
        if (Firebase.apps.isEmpty) {
          await Firebase.initializeApp();
        }
        _messaging = FirebaseMessaging.instance;
      }

      try {
        runZonedGuarded(
          () {
            FirebaseMessaging.onBackgroundMessage(
              firebaseMessagingBackgroundHandler,
            );
          },
          (error, stack) {
            // Native background handler registration may fail in non-native or test environments
          },
        );
      } catch (_) {
        // Native background handler registration may fail in non-native or test environments
      }

      _isInitialized = true;
      return true;
    } catch (_) {
      _isInitialized = false;
      return false;
    }
  }

  /// Requests notification permissions contextually.
  Future<bool> requestPermission() async {
    try {
      final settings = await _instance.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      return settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional;
    } catch (_) {
      return false;
    }
  }

  /// Safely retrieves the current FCM registration token.
  ///
  /// Returns `null` if Firebase is unavailable or fails due to network/platform errors.
  Future<String?> getToken() async {
    try {
      return await _instance.getToken();
    } catch (_) {
      return null;
    }
  }

  /// Stream of token refreshes.
  Stream<String> get onTokenRefresh {
    final override = _onTokenRefreshOverride;
    if (override != null) return override;
    try {
      return _instance.onTokenRefresh;
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// Stream of FCM messages received while the application is in the foreground.
  Stream<RemoteMessage> get onMessage {
    final override = _onMessageOverride;
    if (override != null) return override;
    try {
      return FirebaseMessaging.onMessage;
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// Stream of FCM messages clicked by the user from the background.
  Stream<RemoteMessage> get onMessageOpenedApp {
    final override = _onMessageOpenedAppOverride;
    if (override != null) return override;
    try {
      return FirebaseMessaging.onMessageOpenedApp;
    } catch (_) {
      return const Stream.empty();
    }
  }

  /// Retrieves the initial FCM message if the application was launched from a terminated state via a notification click.
  Future<RemoteMessage?> getInitialMessage() async {
    try {
      return await _instance.getInitialMessage();
    } catch (_) {
      return null;
    }
  }
}
