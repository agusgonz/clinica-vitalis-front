/// Abstract contract for appointment reminder scheduling, allowing
/// deterministic unit tests without real hardware or native plugin bindings.
abstract interface class ReminderService {
  /// Schedules a reminder notification for a medical appointment.
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  });

  /// Cancels an existing scheduled reminder by its [id].
  Future<void> cancelReminder(int id);

  /// Cancels all scheduled reminders.
  Future<void> cancelAllReminders();

  /// Checks whether reminder notifications are currently permitted.
  Future<bool> isAllowed();
}
