import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

import '../../core/platform/app_capabilities.dart';
import '../../core/time/clock.dart';
import 'notification_service_contract.dart';

/// Service for initialization and dispatch of local and scheduled notifications.
///
/// Implements Android native channels for clinical notifications:
/// - `turnos_llamados`: High priority / Heads-up for immediate doctor calls.
/// - `recordatorios_turnos`: Default importance for appointment reminders 24h in advance.
class LocalNotificationService implements ILocalNotificationService {
  LocalNotificationService({
    FlutterLocalNotificationsPlugin? plugin,
    AppCapabilities? capabilities,
    Clock? clock,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin(),
       _capabilities = capabilities,
       _clock = clock ?? Clock.system;

  final FlutterLocalNotificationsPlugin _plugin;
  final AppCapabilities? _capabilities;
  final Clock _clock;

  bool get _supportsNotifications =>
      _capabilities?.supportsPushNotifications ?? true;

  /// Derives a stable, positive notification ID from an appointment ID.
  static int notificationIdForAppointment(String appointmentId) {
    return appointmentId.hashCode & 0x7FFFFFFF;
  }

  /// Android channel for urgent doctor calls to office (Heads-up / High Priority).
  static const AndroidNotificationChannel appointmentCallsChannel =
      AndroidNotificationChannel(
        'turnos_llamados',
        'Llamados a Consultorio',
        description: 'Avisos inmediatos cuando el médico llama al paciente.',
        importance: Importance.high,
      );

  /// Android channel for scheduled appointment reminders (Default Importance).
  static const AndroidNotificationChannel appointmentRemindersChannel =
      AndroidNotificationChannel(
        'recordatorios_turnos',
        'Recordatorios de Turnos',
        description: 'Recordatorios previos a las citas agendadas.',
        importance: Importance.defaultImportance,
      );

  /// Initializes timezone database, cross-platform settings,
  /// and registers required Android notification channels.
  @override
  Future<bool> initialize({
    void Function(dynamic)? onDidReceiveNotificationResponse,
  }) async {
    if (!_supportsNotifications) return false;

    tz.initializeTimeZones();
    try {
      tz.setLocalLocation(tz.getLocation('America/Argentina/Buenos_Aires'));
    } catch (_) {
      // Fallback if timezone location not found
    }

    const initializationSettingsAndroid = AndroidInitializationSettings(
      '@drawable/ic_notification',
    );
    const initializationSettingsDarwin = DarwinInitializationSettings();
    const initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
      iOS: initializationSettingsDarwin,
    );

    final initialized = await _plugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: onDidReceiveNotificationResponse != null
          ? (response) => onDidReceiveNotificationResponse(response)
          : null,
    );

    final androidImplementation = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidImplementation != null) {
      await androidImplementation.createNotificationChannel(
        appointmentCallsChannel,
      );
      await androidImplementation.createNotificationChannel(
        appointmentRemindersChannel,
      );
    }

    return initialized ?? true;
  }

  /// Requests contextual notification permissions from the user (Android 13+ and iOS).
  @override
  Future<bool> requestPermission() async {
    if (!_supportsNotifications) return false;

    final androidImplementation = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidImplementation != null) {
      final granted = await androidImplementation
          .requestNotificationsPermission();
      return granted ?? false;
    }

    final iosImplementation = _plugin
        .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin
        >();
    if (iosImplementation != null) {
      final granted = await iosImplementation.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }

    return true;
  }

  /// Checks if notifications are currently enabled by the user.
  @override
  Future<bool> isAllowed() async {
    if (!_supportsNotifications) return false;

    final androidImplementation = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    if (androidImplementation != null) {
      final enabled = await androidImplementation.areNotificationsEnabled();
      return enabled ?? false;
    }
    return true;
  }

  /// Schedules an appointment reminder notification at a future date and time
  /// using the `recordatorios_turnos` channel and doze mode tolerance (`inexactAllowWhileIdle`).
  @override
  Future<bool> scheduleAppointmentReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    if (!_supportsNotifications) return false;
    if (scheduledDate.isBefore(_clock.now())) {
      return false;
    }

    final tzDate = tz.TZDateTime.from(scheduledDate, tz.local);
    final notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        appointmentRemindersChannel.id,
        appointmentRemindersChannel.name,
        channelDescription: appointmentRemindersChannel.description,
        importance: appointmentRemindersChannel.importance,
        priority: Priority.defaultPriority,
        icon: '@drawable/ic_notification',
        color: const Color(0xFF0284C7),
      ),
      iOS: const DarwinNotificationDetails(),
    );

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: tzDate,
      notificationDetails: notificationDetails,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: payload,
    );
    return true;
  }

  /// Displays an immediate notification in foreground or office call.
  @override
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String channelId = 'turnos_llamados',
    String? payload,
  }) async {
    if (!_supportsNotifications) return;

    final isUrgent = channelId == appointmentCallsChannel.id;
    final notificationDetails = NotificationDetails(
      android: AndroidNotificationDetails(
        isUrgent ? appointmentCallsChannel.id : appointmentRemindersChannel.id,
        isUrgent
            ? appointmentCallsChannel.name
            : appointmentRemindersChannel.name,
        channelDescription: isUrgent
            ? appointmentCallsChannel.description
            : appointmentRemindersChannel.description,
        importance: isUrgent
            ? appointmentCallsChannel.importance
            : appointmentRemindersChannel.importance,
        priority: isUrgent ? Priority.high : Priority.defaultPriority,
        icon: '@drawable/ic_notification',
        color: const Color(0xFF0284C7),
      ),
      iOS: const DarwinNotificationDetails(),
    );

    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: notificationDetails,
      payload: payload,
    );
  }

  /// Cancels a scheduled notification or alarm by its unique integer ID.
  @override
  Future<void> cancelNotification(int id) async {
    if (!_supportsNotifications) return;
    await _plugin.cancel(id: id);
  }

  /// Cancels all active and scheduled notifications.
  @override
  Future<void> cancelAllNotifications() async {
    if (!_supportsNotifications) return;
    await _plugin.cancelAll();
  }

  /// Gets app launch details if launched from tapping a notification.
  @override
  Future<NotificationAppLaunchDetails?>
  getNotificationAppLaunchDetails() async {
    if (!_supportsNotifications) return null;
    return await _plugin.getNotificationAppLaunchDetails();
  }
}
