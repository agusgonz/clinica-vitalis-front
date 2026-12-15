import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/services/notification_service_contract.dart';

/// In-memory test double (`FakeNotificationService`) implementing [ILocalNotificationService]
/// for unit testing notification flows without physical hardware or native OS bindings.
class FakeNotificationService implements ILocalNotificationService {
  FakeNotificationService({
    this.permissionGranted = true,
    this.notificationsAllowed = true,
    Clock? clock,
  }) : _clock = clock ?? Clock.system;

  final Clock _clock;
  bool permissionGranted;
  bool notificationsAllowed;

  final List<Map<String, dynamic>> scheduledReminders = [];
  final List<Map<String, dynamic>> shownNotifications = [];
  final Set<int> cancelledIds = {};
  bool allCancelled = false;
  int initializeCallCount = 0;

  @override
  Future<bool> initialize({
    void Function(dynamic)? onDidReceiveNotificationResponse,
  }) async {
    initializeCallCount++;
    return true;
  }

  @override
  Future<bool> requestPermission() async {
    return permissionGranted;
  }

  @override
  Future<bool> isAllowed() async {
    return notificationsAllowed;
  }

  @override
  Future<bool> scheduleAppointmentReminder({
    required int id,
    required String title,
    required String body,
    required DateTime scheduledDate,
    String? payload,
  }) async {
    if (!scheduledDate.isAfter(_clock.now())) {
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
  Future<void> showNotification({
    required int id,
    required String title,
    required String body,
    String channelId = 'turnos_llamados',
    String? payload,
  }) async {
    shownNotifications.add({
      'id': id,
      'title': title,
      'body': body,
      'channelId': channelId,
      'payload': payload,
    });
  }

  @override
  Future<void> cancelNotification(int id) async {
    cancelledIds.add(id);
    scheduledReminders.removeWhere((r) => r['id'] == id);
  }

  @override
  Future<void> cancelAllNotifications() async {
    allCancelled = true;
    scheduledReminders.clear();
    shownNotifications.clear();
  }

  @override
  Future<dynamic> getNotificationAppLaunchDetails() async {
    return null;
  }
}
