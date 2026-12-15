import 'package:firebase_messaging/firebase_messaging.dart';

import '../../core/platform/app_capabilities.dart';
import '../../core/time/clock.dart';
import '../../domain/models/app_notification.dart';
import '../../domain/models/appointment.dart';
import '../local/notifications_dao.dart';
import '../services/firebase_push_service.dart';
import '../services/http_notification_service.dart';
import '../services/local_notification_service.dart';
import '../services/local_reminder_service.dart';
import '../services/notification_service.dart';
import '../services/notification_service_contract.dart';
import '../services/reminder_service.dart';

/// Repository acting as the single source of truth for patient notifications.
class NotificationRepository {
  NotificationRepository({
    required INotificationService service,
    ILocalNotificationService? localNotificationService,
    ReminderService? reminderService,
    FirebasePushService? firebasePushService,
    AppCapabilities? capabilities,
    NotificationsDao? notificationsDao,
    Clock? clock,
    bool? useLocalInboxOnly,
  }) : _service = service,
       _clock = clock ?? Clock.system,
       _localNotificationService =
           localNotificationService ?? LocalNotificationService(clock: clock),
       _reminderServiceOverride = reminderService,
       _firebasePushService = firebasePushService,
       _capabilities = capabilities,
       _notificationsDao = notificationsDao,
       _useLocalInboxOnly =
           useLocalInboxOnly ??
           (service is HttpNotificationService ||
               service is EmptyNotificationService);

  final INotificationService _service;
  final ILocalNotificationService _localNotificationService;
  final ReminderService? _reminderServiceOverride;
  final FirebasePushService? _firebasePushService;
  final AppCapabilities? _capabilities;
  final NotificationsDao? _notificationsDao;
  final Clock _clock;
  final bool _useLocalInboxOnly;
  List<AppNotification>? _cache;

  ReminderService get _reminderService =>
      _reminderServiceOverride ??
      LocalReminderService(
        localNotificationService: _localNotificationService,
        clock: _clock,
      );

  static String _reminderInboxId(String appointmentId) =>
      'reminder_$appointmentId';

  int generateNotificationId(String appointmentId) {
    return appointmentId.hashCode & 0x7FFFFFFF;
  }

  /// Fetches notifications from memory cache, local SQLite inbox (`notifications_inbox`),
  /// or remote service (when a remote feed is configured).
  Future<List<AppNotification>> getNotifications({
    bool forceRefresh = false,
  }) async {
    if (_useLocalInboxOnly) {
      final cached = _cache;
      if (cached != null && !forceRefresh) {
        return cached;
      }
      final daoRecords = await _notificationsDao?.getAll() ?? const [];
      final localNotifications = daoRecords
          .map((r) => r.toDomain())
          .toList(growable: true);
      _cache = localNotifications;
      return localNotifications;
    }

    final cached = _cache;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    List<Map<String, dynamic>> raw;
    var fetchedFromNetwork = false;
    try {
      raw = await _service.getNotifications();
      fetchedFromNetwork = true;
    } catch (_) {
      final daoRecords = await _notificationsDao?.getAll();
      if (daoRecords != null && daoRecords.isNotEmpty) {
        final localNotifications = daoRecords
            .map((r) => r.toDomain())
            .toList(growable: true);
        _cache = localNotifications;
        return localNotifications;
      }
      raw = NotificationService.defaultNotifications;
    }

    final notifications = raw
        .map((m) {
          NotificationType type;
          switch (m['type']) {
            case 'appointmentReminder':
              type = NotificationType.appointmentReminder;
              break;
            case 'resultAvailable':
              type = NotificationType.resultAvailable;
              break;
            default:
              type = NotificationType.general;
          }

          return AppNotification(
            id: (m['id'] ?? m['_id'] ?? '').toString(),
            title: (m['title'] ?? '').toString(),
            message: (m['message'] ?? '').toString(),
            date: (m['date'] ?? '').toString(),
            isRead: m['is_read'] as bool? ?? false,
            type: type,
          );
        })
        .toList(growable: true);

    _cache = notifications;
    if (fetchedFromNetwork && _notificationsDao != null) {
      final now = _clock.now();
      await _notificationsDao.replaceAll(
        notifications
            .map((n) => CachedNotificationRecord.fromDomain(n, receivedAt: now))
            .toList(),
      );
    }
    return notifications;
  }

  /// Returns the count of unread notifications.
  Future<int> getUnreadCount() async {
    final notifications = await getNotifications();
    return notifications.where((n) => !n.isRead).length;
  }

  Future<void> markAsRead(String id) async {
    if (!_useLocalInboxOnly) {
      try {
        await _service.markAsRead(id);
      } catch (_) {
        // Ignore network failure when marking as read offline/standalone
      }
    }

    await _notificationsDao?.markAsRead(id);

    final cache = _cache;
    if (cache != null) {
      final index = cache.indexWhere((n) => n.id == id);
      if (index != -1) {
        final current = cache[index];
        cache[index] = AppNotification(
          id: current.id,
          title: current.title,
          message: current.message,
          date: current.date,
          isRead: true,
          type: current.type,
        );
      }
    }
  }

  /// Persists an incoming foreground/opened FCM [RemoteMessage] into the local SQLite inbox.
  Future<AppNotification?> recordPushMessage(RemoteMessage message) async {
    final record = buildNotificationRecordFromRemoteMessage(
      message,
      clock: _clock,
    );
    if (record == null) {
      return null;
    }
    await _upsertLocalInboxNotification(record);
    return record.toDomain();
  }

  /// Saves or updates a notification entry directly in the local SQLite inbox.
  Future<AppNotification> saveLocalNotification({
    required String id,
    required String title,
    required String message,
    String? dateLabel,
    NotificationType type = NotificationType.general,
    bool isRead = false,
    DateTime? receivedAt,
  }) async {
    final now = receivedAt ?? _clock.now();
    final record = CachedNotificationRecord(
      id: id,
      title: title,
      message: message,
      dateLabel: dateLabel ?? formatNotificationTimestamp(now),
      type: type.name,
      isRead: isRead,
      receivedAt: now,
    );
    await _upsertLocalInboxNotification(record);
    return record.toDomain();
  }

  Future<void> _upsertLocalInboxNotification(
    CachedNotificationRecord record,
  ) async {
    await _notificationsDao?.upsertAll([record]);

    final cache = _cache;
    if (cache != null) {
      final domainItem = record.toDomain();
      final existingIndex = cache.indexWhere((n) => n.id == domainItem.id);
      if (existingIndex != -1) {
        cache[existingIndex] = domainItem;
      } else {
        cache.insert(0, domainItem);
      }
    }
  }

  /// Clears all cached notifications in memory.
  void clearCache() {
    _cache = null;
  }

  /// Clears both memory and SQLite inbox notifications cache.
  Future<void> clearAllStorage() async {
    clearCache();
    await _notificationsDao?.clear();
  }

  Future<bool> requestNotificationPermission() async {
    return await _localNotificationService.requestPermission();
  }

  Future<bool> areNotificationsEnabled() async {
    return await _localNotificationService.isAllowed();
  }

  Future<bool> scheduleAppointmentReminder({
    required String appointmentId,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    final notificationId = generateNotificationId(appointmentId);
    final scheduled = await _reminderService.scheduleReminder(
      id: notificationId,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      payload: payload,
    );
    if (scheduled) {
      await _upsertLocalInboxNotification(
        CachedNotificationRecord(
          id: _reminderInboxId(appointmentId),
          title: title,
          message: body,
          dateLabel: formatNotificationTimestamp(scheduledDate),
          type: NotificationType.appointmentReminder.name,
          isRead: false,
          receivedAt: _clock.now(),
        ),
      );
    }
    return scheduled;
  }

  /// Schedules a reminder for an [Appointment], calculating reminder date
  /// via `appointment.scheduledDateTime.subtract(const Duration(hours: 24))`
  /// with strict temporal validation in domain (discarding past dates).
  Future<bool> scheduleReminderForAppointment(
    Appointment appointment, {
    String? title,
    String? body,
  }) async {
    final reminderDate = appointment.reminderDate;
    if (reminderDate == null || !reminderDate.isAfter(_clock.now())) {
      return false;
    }

    return await scheduleAppointmentReminder(
      appointmentId: appointment.id,
      title: title ?? 'Recordatorio de Turno',
      body:
          body ??
          'Tiene una cita programada con ${appointment.doctor.name} (${appointment.doctor.specialty}) mañana.',
      scheduledDate: reminderDate,
      payload: appointment.id,
    );
  }

  Future<void> cancelAppointmentReminder(String appointmentId) async {
    final notificationId = generateNotificationId(appointmentId);
    await _reminderService.cancelReminder(notificationId);
    final inboxId = _reminderInboxId(appointmentId);
    await _notificationsDao?.deleteById(inboxId);
    _cache?.removeWhere((n) => n.id == inboxId);
  }

  Future<bool> registerDeviceToken({String? token, String? device}) async {
    try {
      final fcmToken = token ?? await _firebasePushService?.getToken();
      if (fcmToken == null || fcmToken.trim().isEmpty) return false;
      final resolvedDevice = device ?? _capabilities?.pushDevicePlatform;
      await _service.registerDeviceToken(fcmToken, device: resolvedDevice);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> unregisterDeviceToken({String? token}) async {
    try {
      final fcmToken = token ?? await _firebasePushService?.getToken();
      if (fcmToken == null || fcmToken.trim().isEmpty) return false;
      await _service.unregisterDeviceToken(token: fcmToken);
      return true;
    } catch (_) {
      return false;
    }
  }
}
