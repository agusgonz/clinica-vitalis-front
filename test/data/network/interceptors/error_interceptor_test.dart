import 'dart:async';
import 'dart:io';

import 'package:clinica_vitalis_app/core/services/clinical_event_bus.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestErrorHandler extends ErrorInterceptorHandler {
  DioException? rejectedError;

  @override
  void reject(DioException error, [bool isHandlerCycle = false]) {
    rejectedError = error;
  }
}

void main() {
  group('ErrorInterceptor', () {
    final requestOptions = RequestOptions(path: '/citas');

    test('normaliza 401 a UnauthorizedException y ejecuta callback onUnauthorized y emite SessionExpired', () async {
      bool unauthorizedCalled = false;
      final eventBus = ClinicalEventBus();
      SessionExpired? emittedEvent;
      final sub = eventBus.on<SessionExpired>().listen((e) => emittedEvent = e);

      final interceptor = ErrorInterceptor(
        eventBus: eventBus,
        onUnauthorized: () {
          unauthorizedCalled = true;
        },
      );

      final dioError = DioException(
        requestOptions: requestOptions,
        response: Response(requestOptions: requestOptions, statusCode: 401),
      );

      final normalized = ErrorInterceptor.normalizeDioError(dioError);
      expect(normalized, isA<UnauthorizedException>());
      expect(normalized.statusCode, equals(401));

      final handler = _TestErrorHandler();
      interceptor.onError(dioError, handler);
      await pumpEventQueue();

      expect(unauthorizedCalled, isTrue);
      expect(emittedEvent, equals(const SessionExpired()));
      expect(handler.rejectedError?.error, isA<UnauthorizedException>());
      await sub.cancel();
      await eventBus.dispose();
    });

    test('normaliza 403 a ForbiddenException sin cerrar sesion ni llamar onUnauthorized', () async {
      var unauthorizedCalled = false;
      final eventBus = ClinicalEventBus();
      SessionExpired? emittedEvent;
      final sub = eventBus.on<SessionExpired>().listen((e) => emittedEvent = e);

      final interceptor = ErrorInterceptor(
        eventBus: eventBus,
        onUnauthorized: () {
          unauthorizedCalled = true;
        },
      );

      final dioError = DioException(
        requestOptions: requestOptions,
        response: Response(requestOptions: requestOptions, statusCode: 403),
      );

      final normalized = ErrorInterceptor.normalizeDioError(dioError);
      expect(normalized, isA<ForbiddenException>());
      expect(normalized.statusCode, equals(403));

      final handler = _TestErrorHandler();
      interceptor.onError(dioError, handler);
      await pumpEventQueue();

      expect(unauthorizedCalled, isFalse);
      expect(emittedEvent, isNull);
      expect(handler.rejectedError?.error, isA<ForbiddenException>());
      await sub.cancel();
      await eventBus.dispose();
    });

    test('normaliza 404 a NotFoundException', () {
      final dioError = DioException(
        requestOptions: requestOptions,
        response: Response(requestOptions: requestOptions, statusCode: 404),
      );

      final normalized = ErrorInterceptor.normalizeDioError(dioError);
      expect(normalized, isA<NotFoundException>());
      expect(normalized.statusCode, equals(404));
    });

    test('normaliza 500 a ServerException', () {
      final dioError = DioException(
        requestOptions: requestOptions,
        response: Response(requestOptions: requestOptions, statusCode: 500),
      );

      final normalized = ErrorInterceptor.normalizeDioError(dioError);
      expect(normalized, isA<ServerException>());
      expect(normalized.statusCode, equals(500));
    });

    test('normaliza timeouts a TimeoutNetworkException', () {
      final timeoutTypes = [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ];

      for (final type in timeoutTypes) {
        final dioError = DioException(
          requestOptions: requestOptions,
          type: type,
        );

        final normalized = ErrorInterceptor.normalizeDioError(dioError);
        expect(normalized, isA<TimeoutNetworkException>());
      }
    });

    test('normaliza error de conexion a NetworkConnectionException', () {
      final dioError = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.connectionError,
      );

      final normalized = ErrorInterceptor.normalizeDioError(dioError);
      expect(normalized, isA<NetworkConnectionException>());
    });

    test('normaliza error de red Web (XMLHttpRequest) a NetworkConnectionException', () {
      final dioError = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.unknown,
        error: 'XMLHttpRequest error.',
      );

      final normalized = ErrorInterceptor.normalizeDioError(dioError);
      expect(normalized, isA<NetworkConnectionException>());
    });

    test('normaliza SocketException en err.error a NetworkConnectionException (red activa sin salida a internet)', () {
      final dioError = DioException(
        requestOptions: requestOptions,
        type: DioExceptionType.unknown,
        error: const SocketException(
          'Failed host lookup: api.clinicavitalis.com',
        ),
      );

      final normalized = ErrorInterceptor.normalizeDioError(dioError);
      expect(normalized, isA<NetworkConnectionException>());
    });

    test(
      'normaliza TimeoutException en err.error a TimeoutNetworkException',
      () {
        final dioError = DioException(
          requestOptions: requestOptions,
          type: DioExceptionType.unknown,
          error: TimeoutException('Operation timed out'),
        );

        final normalized = ErrorInterceptor.normalizeDioError(dioError);
        expect(normalized, isA<TimeoutNetworkException>());
      },
    );

    test(
      'normalizes 400 ApiError into BadRequestException with field errors',
      () {
        final dioError = DioException(
          requestOptions: requestOptions,
          response: Response(
            requestOptions: requestOptions,
            statusCode: 400,
            data: {
              'status': 'fail',
              'statusCode': 400,
              'message': 'Validation failed',
              'errors': [
                {'field': 'email', 'message': 'Invalid email'},
              ],
            },
          ),
        );

        final normalized = ErrorInterceptor.normalizeDioError(dioError);
        expect(normalized, isA<BadRequestException>());
        expect(normalized.statusCode, equals(400));
        expect(normalized.message, equals('Validation failed'));
        expect((normalized as BadRequestException).errors, hasLength(1));
      },
    );

    test(
      'normalizes 409 ApiError into ConflictException with backend message',
      () {
        final dioError = DioException(
          requestOptions: requestOptions,
          response: Response(
            requestOptions: requestOptions,
            statusCode: 409,
            data: {
              'status': 'fail',
              'statusCode': 409,
              'message': 'Appointment slot already booked',
            },
          ),
        );

        final normalized = ErrorInterceptor.normalizeDioError(dioError);
        expect(normalized, isA<ConflictException>());
        expect(normalized.statusCode, equals(409));
        expect(normalized.message, equals('Appointment slot already booked'));
      },
    );
  });
}
