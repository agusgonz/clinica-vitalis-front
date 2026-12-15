import 'package:clinica_vitalis_app/data/services/notification_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockDio extends Mock implements Dio {}

void main() {
  group('NotificationService', () {
    late MockDio mockDio;
    late NotificationService service;

    final dummyNotificationsList = [
      {
        'id': 'notif_1',
        'title': 'Turno Recordatorio',
        'message': 'Dr. Roberto Gómez (Cardiología) hoy 10:30 hs.',
        'date': 'Hace 10 minutos',
        'is_read': false,
        'type': 'appointmentReminder',
      },
      {
        'id': 'notif_2',
        'title': 'Resultado Disponible',
        'message': 'Análisis Clínico de Sangre subido por Laboratorio Central.',
        'date': 'Ayer',
        'is_read': true,
        'type': 'resultAvailable',
      },
    ];

    setUp(() {
      mockDio = MockDio();
      service = NotificationService(dio: mockDio);
    });

    test('inicializa con cliente Dio por defecto cuando no se inyecta uno', () {
      final defaultService = NotificationService();
      expect(defaultService, isNotNull);
    });

    group('getNotifications (GET /api/v1/notificaciones)', () {
      test(
        'obtiene y parsea lista directa de notificaciones exitosamente',
        () async {
          when(() => mockDio.get<dynamic>(NotificationService.endpoint))
              .thenAnswer(
                (_) async => Response(
                  requestOptions: RequestOptions(
                    path: NotificationService.endpoint,
                  ),
                  data: dummyNotificationsList,
                  statusCode: 200,
                ),
              );

          final result = await service.getNotifications();

          expect(result, hasLength(2));
          expect(result[0]['id'], equals('notif_1'));
          expect(result[0]['title'], equals('Turno Recordatorio'));
          expect(result[0]['type'], equals('appointmentReminder'));
          expect(result[1]['id'], equals('notif_2'));
          expect(result[1]['is_read'], equals(true));
          verify(() => mockDio.get<dynamic>(NotificationService.endpoint))
              .called(1);
        },
      );

      test(
        'obtiene y parsea lista cuando viene envuelta en clave data',
        () async {
          when(() => mockDio.get<dynamic>(NotificationService.endpoint))
              .thenAnswer(
                (_) async => Response(
                  requestOptions: RequestOptions(
                    path: NotificationService.endpoint,
                  ),
                  data: {'data': dummyNotificationsList},
                  statusCode: 200,
                ),
              );

          final result = await service.getNotifications();

          expect(result, hasLength(2));
          expect(result[0]['id'], equals('notif_1'));
          verify(() => mockDio.get<dynamic>(NotificationService.endpoint))
              .called(1);
        },
      );

      test(
        'obtiene y parsea lista cuando viene envuelta en clave notificaciones',
        () async {
          when(() => mockDio.get<dynamic>(NotificationService.endpoint))
              .thenAnswer(
                (_) async => Response(
                  requestOptions: RequestOptions(
                    path: NotificationService.endpoint,
                  ),
                  data: {'notificaciones': dummyNotificationsList},
                  statusCode: 200,
                ),
              );

          final result = await service.getNotifications();

          expect(result, hasLength(2));
          expect(result[1]['id'], equals('notif_2'));
          verify(() => mockDio.get<dynamic>(NotificationService.endpoint))
              .called(1);
        },
      );

      test('retorna lista vacia si la respuesta no es una lista ni contiene claves conocidas', () async {
        when(
          () => mockDio.get<dynamic>(NotificationService.endpoint),
        ).thenAnswer(
          (_) async => Response(
            requestOptions: RequestOptions(path: NotificationService.endpoint),
            data: {'unexpected': 'payload'},
            statusCode: 200,
          ),
        );

        final result = await service.getNotifications();

        expect(result, isEmpty);
      });

      test('propaga DioException cuando la peticion GET falla', () async {
        when(
          () => mockDio.get<dynamic>(NotificationService.endpoint),
        ).thenThrow(
          DioException(
            requestOptions: RequestOptions(path: NotificationService.endpoint),
            type: DioExceptionType.connectionTimeout,
            error: 'Connection timeout',
          ),
        );

        expect(() => service.getNotifications(), throwsA(isA<DioException>()));
        verify(() => mockDio.get<dynamic>(NotificationService.endpoint))
            .called(1);
      });
    });

    group('markAsRead (PUT /api/v1/notificaciones/:id/leida)', () {
      test(
        'marca notificacion como leida y retorna el mapa actualizado',
        () async {
          const notifId = 'notif_1';
          const expectedPath = '${NotificationService.endpoint}/$notifId/leida';

          when(() => mockDio.put<dynamic>(expectedPath)).thenAnswer(
            (_) async => Response(
              requestOptions: RequestOptions(path: expectedPath),
              data: {
                'id': notifId,
                'is_read': true,
                'message': 'Notificación marcada como leída.',
              },
              statusCode: 200,
            ),
          );

          final result = await service.markAsRead(notifId);

          expect(result['id'], equals(notifId));
          expect(result['is_read'], equals(true));
          verify(() => mockDio.put<dynamic>(expectedPath)).called(1);
        },
      );

      test(
        'retorna mapa fallback con is_read true si la API no devuelve mapa',
        () async {
          const notifId = 'notif_2';
          const expectedPath = '${NotificationService.endpoint}/$notifId/leida';

          when(() => mockDio.put<dynamic>(expectedPath)).thenAnswer(
            (_) async => Response(
              requestOptions: RequestOptions(path: expectedPath),
              data: null,
              statusCode: 204,
            ),
          );

          final result = await service.markAsRead(notifId);

          expect(result['id'], equals(notifId));
          expect(result['is_read'], isTrue);
          verify(() => mockDio.put<dynamic>(expectedPath)).called(1);
        },
      );

      test('propaga DioException cuando la peticion PUT falla', () async {
        const notifId = 'notif_error';
        const expectedPath = '${NotificationService.endpoint}/$notifId/leida';

        when(() => mockDio.put<dynamic>(expectedPath)).thenThrow(
          DioException(
            requestOptions: RequestOptions(path: expectedPath),
            response: Response(
              requestOptions: RequestOptions(path: expectedPath),
              statusCode: 404,
            ),
            type: DioExceptionType.badResponse,
          ),
        );

        expect(() => service.markAsRead(notifId), throwsA(isA<DioException>()));
        verify(() => mockDio.put<dynamic>(expectedPath)).called(1);
      });
    });

    group('registerDeviceToken (POST /api/v1/dispositivos/token)', () {
      test(
        'envia token de dispositivo y retorna mapa de respuesta exitoso',
        () async {
          const token = 'fcm_token_123';
          const expectedPath = NotificationService.deviceTokenEndpoint;

          when(
            () => mockDio.post<dynamic>(
              expectedPath,
              data: {'token': token, 'device': 'Android'},
            ),
          ).thenAnswer(
            (_) async => Response(
              requestOptions: RequestOptions(path: expectedPath),
              data: {'success': true, 'message': 'Token registrado'},
              statusCode: 200,
            ),
          );

          final result = await service.registerDeviceToken(
            token,
            device: 'Android',
          );

          expect(result['success'], isTrue);
          expect(result['message'], equals('Token registrado'));
          verify(
            () => mockDio.post<dynamic>(
              expectedPath,
              data: {'token': token, 'device': 'Android'},
            ),
          ).called(1);
        },
      );

      test(
        'retorna mapa fallback exitoso si la API no devuelve un mapa',
        () async {
          const token = 'fcm_token_456';
          const expectedPath = NotificationService.deviceTokenEndpoint;

          when(
            () => mockDio.post<dynamic>(expectedPath, data: {'token': token}),
          ).thenAnswer(
            (_) async => Response(
              requestOptions: RequestOptions(path: expectedPath),
              data: null,
              statusCode: 200,
            ),
          );

          final result = await service.registerDeviceToken(token);

          expect(result['success'], isTrue);
          verify(
            () => mockDio.post<dynamic>(expectedPath, data: {'token': token}),
          ).called(1);
        },
      );

      test('propaga DioException cuando la peticion POST falla', () async {
        const token = 'invalid_token';
        const expectedPath = NotificationService.deviceTokenEndpoint;

        when(() => mockDio.post<dynamic>(expectedPath, data: {'token': token}))
            .thenThrow(
              DioException(
                requestOptions: RequestOptions(path: expectedPath),
                response: Response(
                  requestOptions: RequestOptions(path: expectedPath),
                  statusCode: 400,
                ),
                type: DioExceptionType.badResponse,
              ),
            );

        expect(
          () => service.registerDeviceToken(token),
          throwsA(isA<DioException>()),
        );
      });
    });

    group('unregisterDeviceToken (DELETE /api/v1/dispositivos/token)', () {
      test(
        'elimina token de dispositivo y retorna respuesta exitosa',
        () async {
          const token = 'fcm_token_123';
          const expectedPath = NotificationService.deviceTokenEndpoint;

          when(
            () => mockDio.delete<dynamic>(expectedPath, data: {'token': token}),
          ).thenAnswer(
            (_) async => Response(
              requestOptions: RequestOptions(path: expectedPath),
              data: {'success': true, 'message': 'Token eliminado'},
              statusCode: 200,
            ),
          );

          final result = await service.unregisterDeviceToken(token: token);

          expect(result['success'], isTrue);
          expect(result['message'], equals('Token eliminado'));
          verify(
            () => mockDio.delete<dynamic>(expectedPath, data: {'token': token}),
          ).called(1);
        },
      );
    });
  });

  group('EmptyNotificationService', () {
    test('getNotifications returns an empty list', () async {
      const emptyService = EmptyNotificationService();
      final notifications = await emptyService.getNotifications();

      expect(notifications, isEmpty);
    });
  });
}
