import 'dart:convert';

import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/auth_interceptor.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/secure_logging_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AuthInterceptor', () {
    test('inyecta Authorization: Bearer <token> cuando hay token y la ruta no es publica', () async {
      final interceptor = AuthInterceptor(
        tokenProvider: () async => 'jwt_secret_token_123',
      );

      final options = RequestOptions(path: '/citas/disponibles');
      final handler = RequestInterceptorHandler();

      await interceptor.onRequest(options, handler);

      expect(
        options.headers['Authorization'],
        equals('Bearer jwt_secret_token_123'),
      );
    });

    test('no inyecta cabecera Authorization en endpoints publicos de autenticacion', () async {
      final interceptor = AuthInterceptor(
        tokenProvider: () async => 'jwt_secret_token_123',
      );

      final loginOptions = RequestOptions(path: '/auth/login', method: 'POST');
      final loginHandler = RequestInterceptorHandler();
      await interceptor.onRequest(loginOptions, loginHandler);

      final registerOptions = RequestOptions(
        path: '/auth/register',
        method: 'POST',
      );
      final registerHandler = RequestInterceptorHandler();
      await interceptor.onRequest(registerOptions, registerHandler);

      final healthOptions = RequestOptions(path: '/health', method: 'GET');
      await interceptor.onRequest(healthOptions, RequestInterceptorHandler());

      expect(loginOptions.headers['Authorization'], isNull);
      expect(registerOptions.headers['Authorization'], isNull);
      expect(healthOptions.headers['Authorization'], isNull);
    });

    test('no altera cabeceras si el token es nulo o vacio', () async {
      final interceptor = AuthInterceptor(tokenProvider: () async => null);

      final options = RequestOptions(path: '/paciente/perfil');
      final handler = RequestInterceptorHandler();

      await interceptor.onRequest(options, handler);

      expect(options.headers['Authorization'], isNull);
    });

    test('skips Authorization header on POST /auth/refresh and GET /availability public endpoints', () async {
      final interceptor = AuthInterceptor(
        tokenProvider: () async => 'jwt_secret_token_123',
      );

      final refreshOptions = RequestOptions(
        path: '/auth/refresh',
        method: 'POST',
      );
      await interceptor.onRequest(refreshOptions, RequestInterceptorHandler());

      final availabilityOptions = RequestOptions(
        path: '/availability?practitionerId=doc_1&date=2026-11-21',
        method: 'GET',
      );
      await interceptor.onRequest(
        availabilityOptions,
        RequestInterceptorHandler(),
      );

      expect(refreshOptions.headers['Authorization'], isNull);
      expect(availabilityOptions.headers['Authorization'], isNull);
    });

    test('attaches Authorization header on GET and POST /practitioners/:id/availability', () async {
      final interceptor = AuthInterceptor(
        tokenProvider: () async => 'jwt_secret_token_123',
      );

      final getPractitionerAvailability = RequestOptions(
        path: '/practitioners/doc_1/availability',
        method: 'GET',
      );
      await interceptor.onRequest(
        getPractitionerAvailability,
        RequestInterceptorHandler(),
      );

      final postPractitionerAvailability = RequestOptions(
        path: '/practitioners/doc_1/availability',
        method: 'POST',
      );
      await interceptor.onRequest(
        postPractitionerAvailability,
        RequestInterceptorHandler(),
      );

      final postAvailability = RequestOptions(
        path: '/availability',
        method: 'POST',
      );
      await interceptor.onRequest(
        postAvailability,
        RequestInterceptorHandler(),
      );

      expect(
        getPractitionerAvailability.headers['Authorization'],
        equals('Bearer jwt_secret_token_123'),
      );
      expect(
        postPractitionerAvailability.headers['Authorization'],
        equals('Bearer jwt_secret_token_123'),
      );
      expect(
        postAvailability.headers['Authorization'],
        equals('Bearer jwt_secret_token_123'),
      );
    });

    test(
      'refreshes access token and retries request on 401 response',
      () async {
        final retryDio = Dio(
          BaseOptions(baseUrl: 'http://localhost:3000/api/v1'),
        );
        retryDio.interceptors.add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              expect(
                options.headers['Authorization'],
                equals('Bearer fresh_token_456'),
              );
              handler.resolve(
                Response(
                  requestOptions: options,
                  statusCode: 200,
                  data: {'status': 'success'},
                ),
              );
            },
          ),
        );

        final interceptor = AuthInterceptor(
          tokenProvider: () async => 'expired_token_123',
          onRefreshToken: () async => 'fresh_token_456',
          retryDio: retryDio,
        );

        final requestOptions = RequestOptions(
          baseUrl: 'http://localhost:3000/api/v1',
          path: '/citas/mias',
        );
        final dioError = DioException(
          requestOptions: requestOptions,
          response: Response(requestOptions: requestOptions, statusCode: 401),
        );
        final errorHandler = _TestAuthErrorHandler();

        await interceptor.onError(dioError, errorHandler);

        expect(errorHandler.resolvedResponse?.statusCode, equals(200));
        expect(errorHandler.passedError, isNull);
      },
    );

    test(
      'clears tokens and triggers onSessionExpired when refresh fails',
      () async {
        var sessionExpiredCalled = false;
        final interceptor = AuthInterceptor(
          onRefreshToken: () async => null,
          onSessionExpired: () => sessionExpiredCalled = true,
        );

        final requestOptions = RequestOptions(path: '/citas/mias');
        final dioError = DioException(
          requestOptions: requestOptions,
          response: Response(requestOptions: requestOptions, statusCode: 401),
        );
        final errorHandler = _TestAuthErrorHandler();

        await interceptor.onError(dioError, errorHandler);

        expect(sessionExpiredCalled, isTrue);
        expect(errorHandler.passedError, equals(dioError));
        expect(errorHandler.resolvedResponse, isNull);
      },
    );

    test('createRetryClient includes SecureLoggingInterceptor and ErrorInterceptor by default', () {
      final interceptor = AuthInterceptor();
      final retryClient = interceptor.createRetryClient(
        RequestOptions(
          baseUrl: 'http://localhost:3000/api/v1',
          path: '/appointments/my',
        ),
      );

      expect(
        retryClient.interceptors.any((i) => i is SecureLoggingInterceptor),
        isTrue,
      );
      expect(
        retryClient.interceptors.any((i) => i is ErrorInterceptor),
        isTrue,
      );
    });

    test('preserves normalized ServerException and keeps session when retry returns 500', () async {
      var sessionExpiredCalled = false;
      final retryDio = Dio(
        BaseOptions(baseUrl: 'http://localhost:3000/api/v1'),
      );
      retryDio.interceptors.addAll([
        SecureLoggingInterceptor(),
        ErrorInterceptor(),
        InterceptorsWrapper(
          onRequest: (options, handler) {
            handler.reject(
              DioException(
                requestOptions: options,
                response: Response(
                  requestOptions: options,
                  statusCode: 500,
                  data: {'message': 'Error interno'},
                ),
              ),
              true,
            );
          },
        ),
      ]);

      final interceptor = AuthInterceptor(
        onRefreshToken: () async => 'fresh_token_456',
        onSessionExpired: () => sessionExpiredCalled = true,
        retryDio: retryDio,
      );

      final requestOptions = RequestOptions(
        baseUrl: 'http://localhost:3000/api/v1',
        path: '/appointments/my',
      );
      final dioError = DioException(
        requestOptions: requestOptions,
        response: Response(requestOptions: requestOptions, statusCode: 401),
      );
      final errorHandler = _TestAuthErrorHandler();

      await interceptor.onError(dioError, errorHandler);

      expect(sessionExpiredCalled, isFalse);
      expect(errorHandler.passedError?.error, isA<ServerException>());
    });

    test(
      'triggers onTokenExpiring when JWT exp is near expiry and on 401 refresh',
      () async {
        final expiringCalls = <int?>[];
        final exp =
            DateTime.now()
                .toUtc()
                .add(const Duration(seconds: 45))
                .millisecondsSinceEpoch ~/
            1000;
        final payload = base64Url.encode(utf8.encode(jsonEncode({'exp': exp})));
        final nearExpiryJwt = 'eyJhbGciOiJIUzI1NiJ9.$payload.sig';

        final interceptor = AuthInterceptor(
          tokenProvider: () async => nearExpiryJwt,
          onRefreshToken: () async => 'new_access_token',
          onTokenExpiring: expiringCalls.add,
          retryDio: Dio()
            ..interceptors.add(
              InterceptorsWrapper(
                onRequest: (options, handler) => handler.resolve(
                  Response(requestOptions: options, statusCode: 200),
                ),
              ),
            ),
        );

        await interceptor.onRequest(
          RequestOptions(path: '/appointments/my', method: 'GET'),
          RequestInterceptorHandler(),
        );
        expect(expiringCalls, hasLength(1));
        expect(expiringCalls.single, lessThanOrEqualTo(45));

        final errOptions = RequestOptions(path: '/appointments/my');
        await interceptor.onError(
          DioException(
            requestOptions: errOptions,
            response: Response(requestOptions: errOptions, statusCode: 401),
          ),
          _TestAuthErrorHandler(),
        );
        expect(expiringCalls, hasLength(2));
        expect(expiringCalls.last, equals(0));
      },
    );
  });
}

class _TestAuthErrorHandler extends ErrorInterceptorHandler {
  Response<dynamic>? resolvedResponse;
  DioException? passedError;

  @override
  void resolve(Response<dynamic> response) {
    resolvedResponse = response;
  }

  @override
  void next(DioException err) {
    passedError = err;
  }
}
