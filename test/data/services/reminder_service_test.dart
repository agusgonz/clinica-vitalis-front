import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_reminder_service.dart';

void main() {
  group('FakeReminderService & Clock (T013 & T014)', () {
    late FakeReminderService fakeReminderService;
    late FixedClock fixedClock;

    setUp(() {
      fixedClock = FixedClock(DateTime(2026, 11, 2, 10, 0));
      fakeReminderService = FakeReminderService(clock: fixedClock);
    });

    test(
      'rechaza programar recordatorio en el pasado (determinista con Clock)',
      () async {
        final pastDate = DateTime(2026, 11, 2, 9, 0); // 1 hora antes
        final success = await fakeReminderService.scheduleReminder(
          id: 1,
          title: 'Turno Pasado',
          body: 'Aviso',
          scheduledDate: pastDate,
        );

        expect(success, isFalse);
        expect(fakeReminderService.scheduledReminders, isEmpty);
      },
    );

    test(
      'acepta programar recordatorio en el futuro (determinista con Clock)',
      () async {
        final futureDate = DateTime(2026, 11, 2, 12, 0); // 2 horas despues
        final success = await fakeReminderService.scheduleReminder(
          id: 2,
          title: 'Turno Futuro',
          body: 'Aviso',
          scheduledDate: futureDate,
          payload: '101',
        );

        expect(success, isTrue);
        expect(fakeReminderService.scheduledReminders, hasLength(1));
        expect(fakeReminderService.scheduledReminders.first['id'], equals(2));
      },
    );

    test('cancelReminder elimina recordatorio especifico', () async {
      final futureDate = DateTime(2026, 11, 2, 12, 0);
      await fakeReminderService.scheduleReminder(
        id: 3,
        title: 'Recordatorio',
        body: 'Cuerpo',
        scheduledDate: futureDate,
      );
      expect(fakeReminderService.scheduledReminders, hasLength(1));

      await fakeReminderService.cancelReminder(3);
      expect(fakeReminderService.cancelledIds, contains(3));
      expect(fakeReminderService.scheduledReminders, isEmpty);
    });

    test('cancelAllReminders limpia todos los recordatorios', () async {
      final futureDate = DateTime(2026, 11, 2, 12, 0);
      await fakeReminderService.scheduleReminder(
        id: 4,
        title: 'R1',
        body: 'B1',
        scheduledDate: futureDate,
      );
      await fakeReminderService.cancelAllReminders();

      expect(fakeReminderService.allCancelled, isTrue);
      expect(fakeReminderService.scheduledReminders, isEmpty);
    });
  });
}
