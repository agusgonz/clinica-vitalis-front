import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/services/local_reminder_service.dart';
import 'package:clinica_vitalis_app/data/services/reminder_service.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_notification_service.dart';

void main() {
  group('LocalReminderService', () {
    late FixedClock fixedClock;
    late FakeNotificationService fakeLocalService;
    late LocalReminderService reminderService;

    setUp(() {
      fixedClock = FixedClock(DateTime(2026, 11, 20, 10, 0));
      fakeLocalService = FakeNotificationService(clock: fixedClock);
      reminderService = LocalReminderService(
        localNotificationService: fakeLocalService,
        clock: fixedClock,
      );
    });

    test('implements ReminderService contract', () {
      expect(reminderService, isA<ReminderService>());
    });

    test(
      'rejects past or immediate scheduled dates without invoking local plugin',
      () async {
        final pastResult = await reminderService.scheduleReminder(
          id: 10,
          title: 'Turno Pasado',
          body: 'Aviso',
          scheduledDate: DateTime(2026, 11, 20, 9, 59),
        );
        final exactNowResult = await reminderService.scheduleReminder(
          id: 11,
          title: 'Turno Ahora',
          body: 'Aviso',
          scheduledDate: DateTime(2026, 11, 20, 10, 0),
        );

        expect(pastResult, isFalse);
        expect(exactNowResult, isFalse);
        expect(fakeLocalService.scheduledReminders, isEmpty);
      },
    );

    test(
      'delegates future reminder scheduling to ILocalNotificationService',
      () async {
        final scheduledDate = DateTime(2026, 11, 21, 10, 0);
        final result = await reminderService.scheduleReminder(
          id: 42,
          title: 'Recordatorio de Turno',
          body: 'Consulta médica mañana',
          scheduledDate: scheduledDate,
          payload: 'app-42',
        );

        expect(result, isTrue);
        expect(fakeLocalService.scheduledReminders, hasLength(1));
        expect(fakeLocalService.scheduledReminders.first['id'], equals(42));
        expect(
          fakeLocalService.scheduledReminders.first['payload'],
          equals('app-42'),
        );
      },
    );

    test(
      'cancelReminder and cancelAllReminders delegate to local service',
      () async {
        await reminderService.scheduleReminder(
          id: 1,
          title: 'R1',
          body: 'B1',
          scheduledDate: DateTime(2026, 11, 21, 10, 0),
        );
        await reminderService.scheduleReminder(
          id: 2,
          title: 'R2',
          body: 'B2',
          scheduledDate: DateTime(2026, 11, 22, 10, 0),
        );

        await reminderService.cancelReminder(1);
        expect(fakeLocalService.cancelledIds, contains(1));
        expect(fakeLocalService.scheduledReminders, hasLength(1));

        await reminderService.cancelAllReminders();
        expect(fakeLocalService.allCancelled, isTrue);
        expect(fakeLocalService.scheduledReminders, isEmpty);
      },
    );

    test(
      'isAllowed delegates to ILocalNotificationService.isAllowed',
      () async {
        fakeLocalService.notificationsAllowed = false;
        expect(await reminderService.isAllowed(), isFalse);

        fakeLocalService.notificationsAllowed = true;
        expect(await reminderService.isAllowed(), isTrue);
      },
    );
  });
}
