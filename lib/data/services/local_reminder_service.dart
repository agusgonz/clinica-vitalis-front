import '../../core/time/clock.dart';
import 'local_notification_service.dart';
import 'notification_service_contract.dart';
import 'reminder_service.dart';

/// Production [ReminderService] implementation backed by [ILocalNotificationService].
class LocalReminderService implements ReminderService {
  /// Creates a [LocalReminderService] wrapping [localNotificationService].
  LocalReminderService({
    ILocalNotificationService? localNotificationService,
    Clock? clock,
  }) : _localNotificationService =
           localNotificationService ?? LocalNotificationService(clock: clock),
       _clock = clock ?? Clock.system;

  final ILocalNotificationService _localNotificationService;
  final Clock _clock;

  @override
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    if (!scheduledDate.isAfter(_clock())) {
      return false;
    }

    return _localNotificationService.scheduleAppointmentReminder(
      id: id,
      title: title,
      body: body,
      scheduledDate: scheduledDate,
      payload: payload,
    );
  }

  @override
  Future<void> cancelReminder(int id) {
    return _localNotificationService.cancelNotification(id);
  }

  @override
  Future<void> cancelAllReminders() {
    return _localNotificationService.cancelAllNotifications();
  }

  @override
  Future<bool> isAllowed() {
    return _localNotificationService.isAllowed();
  }
}
