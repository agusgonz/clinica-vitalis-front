import 'dart:convert';
import 'dart:typed_data';

import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/services/http_auth_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _AdapterHandler = ResponseBody Function(
  RequestOptions options,
  Map<String, dynamic>? body,
);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.onFetch);

  final _AdapterHandler onFetch;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    Map<String, dynamic>? decodedBody;
    if (options.data is Map) {
      decodedBody = Map<String, dynamic>.from(options.data as Map);
    }
    return onFetch(options, decodedBody);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(
  Map<String, dynamic> payload, {
  int statusCode = 200,
}) {
  return ResponseBody.fromString(
    jsonEncode(payload),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('HttpAuthService', () {
    test(
      'login sends email and password to /auth/login and unwraps data',
      () async {
        late RequestOptions capturedOptions;
        late Map<String, dynamic>? capturedBody;

        final client = ApiClient(
          baseUrl: 'http://localhost:3000/api/v1',
          interceptors: [ErrorInterceptor()],
        );
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options, body) {
          capturedOptions = options;
          capturedBody = body;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              'user': {
                'id': 'u_1',
                'email': 'maria@vitalis.com',
                'role': 'patient',
                'profileId': 'pac_1',
              },
              'tokens': {
                'accessToken': 'access_abc',
                'refreshToken': 'refresh_xyz',
              },
            },
          });
        });

        final service = HttpAuthService(apiClient: client);
        final result = await service.login(
          email: ' Maria@Vitalis.com ',
          password: 'Secret123!',
        );

        expect(capturedOptions.method, equals('POST'));
        expect(capturedOptions.path, equals('/auth/login'));
        expect(
          capturedBody,
          equals({'email': 'maria@vitalis.com', 'password': 'Secret123!'}),
        );
        expect(result['user']['role'], equals('patient'));
        expect(result['tokens']['accessToken'], equals('access_abc'));
      },
    );

    test('register sends English schema fields to /auth/register', () async {
      late Map<String, dynamic>? capturedBody;

      final client = ApiClient(
        baseUrl: 'http://localhost:3000/api/v1',
        interceptors: [ErrorInterceptor()],
      );
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options, body) {
        capturedBody = body;
        expect(options.path, equals('/auth/register'));
        return _jsonResponse({
          'status': 'success',
          'statusCode': 201,
          'data': {
            'user': {
              'id': 'u_2',
              'email': 'juan@vitalis.com',
              'role': 'patient',
              'patientId': 'pac_2',
            },
            'tokens': {'accessToken': 'access_2', 'refreshToken': 'refresh_2'},
          },
        }, statusCode: 201);
      });

      final service = HttpAuthService(apiClient: client);
      final result = await service.register(
        email: 'Juan@Vitalis.com',
        password: 'Password123!',
        dni: '38.492.102',
        firstName: 'Juan',
        lastName: 'Pérez',
        birthDate: '1990-05-15',
        gender: 'M',
        phone: '2615551234',
        address: 'San Martín 456',
      );

      expect(
        capturedBody,
        equals({
          'email': 'juan@vitalis.com',
          'password': 'Password123!',
          'dni': '38492102',
          'firstName': 'Juan',
          'lastName': 'Pérez',
          'birthDate': '1990-05-15',
          'gender': 'M',
          'phone': '2615551234',
          'address': 'San Martín 456',
        }),
      );
      expect(result['user']['patientId'], equals('pac_2'));
    });

    test('getCurrentUser fetches /auth/me and unwraps profile data', () async {
      final client = ApiClient(
        baseUrl: 'http://localhost:3000/api/v1',
        interceptors: [ErrorInterceptor()],
      );
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options, _) {
        expect(options.method, equals('GET'));
        expect(options.path, equals('/auth/me'));
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'id': 'u_1',
            'email': 'maria@vitalis.com',
            'role': 'patient',
            'profileId': 'pac_1',
            'profileModel': 'Patient',
            'profile': {
              '_id': 'pac_1',
              'dni': '38492102',
              'firstName': 'María',
              'lastName': 'González',
            },
          },
        });
      });

      final service = HttpAuthService(apiClient: client);
      final me = await service.getCurrentUser();

      expect(me['profileId'], equals('pac_1'));
      expect(me['profile']['firstName'], equals('María'));
    });

    test(
      'maps 401 ApiError into AuthException with INVALID_CREDENTIALS',
      () async {
        final client = ApiClient(
          baseUrl: 'http://localhost:3000/api/v1',
          interceptors: [ErrorInterceptor()],
        );
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((_, _) {
          return _jsonResponse({
            'status': 'fail',
            'statusCode': 401,
            'message': 'Credenciales inválidas',
          }, statusCode: 401);
        });

        final service = HttpAuthService(apiClient: client);

        expect(
          () => service.login(email: 'maria@vitalis.com', password: 'wrong'),
          throwsA(
            isA<AuthException>()
                .having((e) => e.code, 'code', 'INVALID_CREDENTIALS')
                .having((e) => e.message, 'message', 'Credenciales inválidas'),
          ),
        );
      },
    );

    test('logout posts refreshToken to /auth/logout', () async {
      late Map<String, dynamic>? capturedBody;
      late Map<String, dynamic> capturedHeaders;

      final client = ApiClient(
        baseUrl: 'http://localhost:3000/api/v1',
        interceptors: [ErrorInterceptor()],
      );
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options, body) {
        capturedBody = body;
        capturedHeaders = options.headers;
        expect(options.path, equals('/auth/logout'));
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'message': 'Sesión cerrada',
        });
      });

      final service = HttpAuthService(apiClient: client);
      await service.logout(refreshToken: 'refresh_xyz');

      expect(capturedBody, equals({'refreshToken': 'refresh_xyz'}));
      expect(capturedHeaders['x-refresh-token'], equals('refresh_xyz'));
    });
  });
}
