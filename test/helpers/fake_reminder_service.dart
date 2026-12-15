import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/services/reminder_service.dart';

/// In-memory test double (`FakeReminderService`) implementing [ReminderService]
/// for deterministic unit tests without real hardware.
class FakeReminderService implements ReminderService {
  FakeReminderService({Clock? clock, this.allowed = true})
    : _clock = clock ?? const SystemClock();

  final Clock _clock;
  bool allowed;

  final List<Map<String, dynamic>> scheduledReminders = [];
  final Set<int> cancelledIds = {};
  bool allCancelled = false;
  int scheduleCallCount = 0;

  @override
  Future<bool> scheduleReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    scheduleCallCount++;
    // Deterministic temporal validation using Clock (T013 / T014)
    if (scheduledDate.isBefore(_clock())) {
      return false;
    }

    scheduledReminders.add({
      'id': id,
      'title': title,
      'body': body,
      'scheduledDate': scheduledDate,
      'payload': payload,
    });
    return true;
  }

  @override
  Future<void> cancelReminder(int id) async {
    cancelledIds.add(id);
    scheduledReminders.removeWhere((r) => r['id'] == id);
  }

  @override
  Future<void> cancelAllReminders() async {
    allCancelled = true;
    scheduledReminders.clear();
  }

  @override
  Future<bool> isAllowed() async {
    return allowed;
  }
}
