import 'package:clinica_vitalis_app/domain/models/app_notification.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('NotificationType', () {
    test('contiene los tres tipos de notificación esperados', () {
      expect(
        NotificationType.values,
        containsAll([
          NotificationType.appointmentReminder,
          NotificationType.resultAvailable,
          NotificationType.general,
        ]),
      );
      expect(NotificationType.values, hasLength(3));
    });
  });

  group('AppNotification', () {
    test('debe instanciar todas sus propiedades correctamente', () {
      const notification = AppNotification(
        id: 'notif_1',
        title: 'Turno Recordatorio',
        message: 'Dr. Roberto Gómez hoy 10:30 hs.',
        date: 'Hace 10 minutos',
        isRead: false,
        type: NotificationType.appointmentReminder,
      );

      expect(notification.id, equals('notif_1'));
      expect(notification.title, equals('Turno Recordatorio'));
      expect(notification.message, equals('Dr. Roberto Gómez hoy 10:30 hs.'));
      expect(notification.date, equals('Hace 10 minutos'));
      expect(notification.isRead, isFalse);
      expect(notification.type, equals(NotificationType.appointmentReminder));
    });
  });
}
