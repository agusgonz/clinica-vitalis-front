import 'package:clinica_vitalis_app/data/services/notification_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

void main() {
  group('Notification Privacy Tests (T008)', () {
    late MockDio mockDio;
    late NotificationService service;

    setUp(() {
      mockDio = MockDio();
      service = NotificationService(dio: mockDio);
    });

    test('las notificaciones del servicio no exponen diagnósticos ni datos médicos sensibles', () async {
      when(() => mockDio.get<dynamic>(NotificationService.endpoint)).thenAnswer(
        (_) async => Response(
          requestOptions: RequestOptions(path: NotificationService.endpoint),
          data: NotificationService.defaultNotifications,
          statusCode: 200,
        ),
      );

      final notifications = await service.getNotifications();

      final sensitiveKeywords = [
        'diagnóstico',
        'positivo',
        'negativo',
        'patología',
        'enfermedad',
      ];

      for (final notif in notifications) {
        final title = (notif['title'] as String).toLowerCase();
        final message = (notif['message'] as String).toLowerCase();

        for (final keyword in sensitiveKeywords) {
          expect(
            title.contains(keyword),
            isFalse,
            reason:
                'El título de la notificación contiene datos sensibles: $keyword',
          );
          expect(
            message.contains(keyword),
            isFalse,
            reason:
                'El mensaje de la notificación contiene datos sensibles: $keyword',
          );
        }
      }
    });
  });
}
