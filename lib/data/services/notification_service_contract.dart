/// Abstract contract interface for local notification services (`ILocalNotificationService`).
///
/// Encapsulates notification scheduling, dispatch, permissions, and cancellation,
/// allowing robust in-memory test doubles (`FakeNotificationService`) for unit testing
/// without relying on physical hardware or native platform plugins.
abstract interface class ILocalNotificationService {
  /// Initializes notification settings and channels.
  Future<bool> initialize({
    void Function(dynamic)? onDidReceiveNotificationResponse,
  });

  /// Requests contextual notification permissions from the user.
  Future<bool> requestPermission();

  /// Checks if notifications are currently enabled.
  Future<bool> isAllowed();

  /// Schedules an appointment reminder notification at a future date and time.
  Future<bool> scheduleAppointmentReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  });

  /// Displays an immediate notification.
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String channelId = 'turnos_llamados',
    String? payload,
  });

  /// Cancels a scheduled notification by its unique integer ID.
  Future<void> cancelNotification(int id);

  /// Cancels all active and scheduled notifications.
  Future<void> cancelAllNotifications();

  /// Gets app launch details if launched from tapping a notification.
  Future<dynamic> getNotificationAppLaunchDetails();
}
