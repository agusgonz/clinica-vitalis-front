import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_notification_service.dart';

void main() {
  group('FakeNotificationService', () {
    late FakeNotificationService fakeService;

    setUp(() {
      fakeService = FakeNotificationService();
    });

    test(
      'inicializa correctamente incrementando el contador de llamadas',
      () async {
        final result = await fakeService.initialize();
        expect(result, isTrue);
        expect(fakeService.initializeCallCount, equals(1));
      },
    );

    test(
      'gestiona permisos y estado de habilitación de notificaciones',
      () async {
        expect(await fakeService.requestPermission(), isTrue);
        expect(await fakeService.isAllowed(), isTrue);

        fakeService.permissionGranted = false;
        fakeService.notificationsAllowed = false;

        expect(await fakeService.requestPermission(), isFalse);
        expect(await fakeService.isAllowed(), isFalse);
      },
    );

    test('scheduleAppointmentReminder rechaza fechas pasadas y registra fechas futuras', () async {
      final pastDate = DateTime.now().subtract(const Duration(hours: 1));
      final futureDate = DateTime.now().add(const Duration(days: 1));

      final resultPast = await fakeService.scheduleAppointmentReminder(
        id: 1,
        title: 'Past',
        body: 'Past body',
        scheduledDate: pastDate,
      );
      expect(resultPast, isFalse);
      expect(fakeService.scheduledReminders, isEmpty);

      final resultFuture = await fakeService.scheduleAppointmentReminder(
        id: 2,
        title: 'Future',
        body: 'Future body',
        scheduledDate: futureDate,
        payload: 'turno_101',
      );
      expect(resultFuture, isTrue);
      expect(fakeService.scheduledReminders, hasLength(1));
      expect(fakeService.scheduledReminders.first['id'], equals(2));
      expect(
        fakeService.scheduledReminders.first['payload'],
        equals('turno_101'),
      );
    });

    test(
      'showNotification almacena notificaciones inmediatas en memoria',
      () async {
        await fakeService.showNotification(
          id: 10,
          title: 'Urgente',
          body: 'Llamado a consultorio',
          channelId: 'turnos_llamados',
          payload: 'turno_100',
        );

        expect(fakeService.shownNotifications, hasLength(1));
        expect(fakeService.shownNotifications.first['id'], equals(10));
        expect(
          fakeService.shownNotifications.first['channelId'],
          equals('turnos_llamados'),
        );
      },
    );

    test('cancelNotification elimina el recordatorio programado y registra el ID cancelado', () async {
      final futureDate = DateTime.now().add(const Duration(days: 1));
      await fakeService.scheduleAppointmentReminder(
        id: 42,
        title: 'Cita',
        body: 'Cita médica',
        scheduledDate: futureDate,
      );

      expect(fakeService.scheduledReminders, hasLength(1));

      await fakeService.cancelNotification(42);
      expect(fakeService.cancelledIds, contains(42));
      expect(fakeService.scheduledReminders, isEmpty);
    });

    test(
      'cancelAllNotifications limpia todos los registros y marca allCancelled',
      () async {
        final futureDate = DateTime.now().add(const Duration(days: 1));
        await fakeService.scheduleAppointmentReminder(
          id: 1,
          title: 'Cita 1',
          body: 'Cuerpo 1',
          scheduledDate: futureDate,
        );
        await fakeService.showNotification(
          id: 2,
          title: 'Cita 2',
          body: 'Cuerpo 2',
        );

        await fakeService.cancelAllNotifications();

        expect(fakeService.allCancelled, isTrue);
        expect(fakeService.scheduledReminders, isEmpty);
        expect(fakeService.shownNotifications, isEmpty);
      },
    );

    test('getNotificationAppLaunchDetails retorna null por defecto', () async {
      final details = await fakeService.getNotificationAppLaunchDetails();
      expect(details, isNull);
    });
  });
}
