import 'dart:convert';
import 'dart:typed_data';

import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/services/http_patient_service.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) => handler(options);
}

ResponseBody _jsonResponse(Map<String, dynamic> body, {int statusCode = 200}) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('HttpPatientService', () {
    test(
      'getProfile requests GET /auth/me and flattens profile with email',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              'id': 'usr_1',
              'email': 'carlos@vitalis.com',
              'role': 'patient',
              'profileId': 'pac_1',
              'profileModel': 'Patient',
              'profile': {
                '_id': 'pac_1',
                'dni': '12345678',
                'firstName': 'Carlos',
                'lastName': 'Santoro',
                'birthDate': '1985-04-20',
                'gender': 'M',
                'phone': '2614445566',
                'address': 'Av. San Martín 1234',
              },
            },
          });
        });

        final service = HttpPatientService(apiClient: client);
        final profile = await service.getProfile();

        expect(captured.method, equals('GET'));
        expect(captured.path, equals('/auth/me'));
        expect(profile['_id'], equals('pac_1'));
        expect(profile['firstName'], equals('Carlos'));
        expect(profile['lastName'], equals('Santoro'));
        expect(profile['email'], equals('carlos@vitalis.com'));
      },
    );

    test('getProfile throws StateError when profile is null', () async {
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'id': 'adm_1',
            'email': 'admin@vitalis.com',
            'role': 'admin',
            'profileId': null,
            'profileModel': null,
            'profile': null,
          },
        });
      });

      final service = HttpPatientService(apiClient: client);

      expect(() => service.getProfile(), throwsStateError);
    });

    test('getPatients and createPatient hit /patients', () async {
      final capturedRequests = <RequestOptions>[];
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        capturedRequests.add(options);
        if (options.method == 'GET') {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {'_id': 'pac_1', 'firstName': 'Carlos', 'lastName': 'Santoro'},
            ],
          });
        }
        return _jsonResponse({
          'status': 'success',
          'statusCode': 201,
          'data': {'_id': 'pac_2', 'firstName': 'Lucía'},
        }, statusCode: 201);
      });

      final service = HttpPatientService(apiClient: client);
      final list = await service.getPatients();
      final created = await service.createPatient(
        patientData: {'firstName': 'Lucía'},
      );

      expect(capturedRequests[0].path, equals('/patients'));
      expect(capturedRequests[0].queryParameters['limit'], equals(100));
      expect(capturedRequests[1].path, equals('/patients'));
      expect(list.first['firstName'], equals('Carlos'));
      expect(created['_id'], equals('pac_2'));
    });

    test('getPatients unwraps paginated patients payload', () async {
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'patients': [
              {'_id': 'pac_9', 'firstName': 'Ana', 'lastName': 'Molina'},
            ],
            'total': 1,
          },
        });
      });

      final service = HttpPatientService(apiClient: client);
      final list = await service.getPatients();

      expect(list, hasLength(1));
      expect(list.first['_id'], equals('pac_9'));
    });

    test('getPatients forwards search query parameter when provided', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': [
            {'_id': 'pac_9', 'firstName': 'Ana', 'lastName': 'Molina'},
          ],
        });
      });

      final service = HttpPatientService(apiClient: client);
      final list = await service.getPatients(search: 'Molina');

      expect(captured.path, equals('/patients'));
      expect(captured.queryParameters['search'], equals('Molina'));
      expect(captured.queryParameters['limit'], equals(100));
      expect(list, hasLength(1));
    });

    test(
      'createPatient normalizes repository payload to Swagger schema',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'data': {
              '_id': 'pac_new',
              'firstName': 'Lucía',
              'lastName': 'Fernández',
            },
          }, statusCode: 201);
        });

        final service = HttpPatientService(apiClient: client);
        final created = await service.createPatient(
          patientData: {
            'name': 'Lucía Fernández',
            'dni': '40.123.456',
            'birth_date': '10/11/1997',
            'sex': 'Femenino',
            'phone': '2614445566',
            'email': 'lucia@vitalis.com',
            'address': 'Av. San Martín 123',
            'plan': 'OSDE 210',
          },
        );

        expect(captured.method, equals('POST'));
        expect(captured.path, equals('/patients'));
        expect(
          captured.data,
          equals({
            'dni': '40123456',
            'firstName': 'Lucía',
            'lastName': 'Fernández',
            'birthDate': '1997-11-10',
            'gender': 'F',
            'phone': '2614445566',
            'address': 'Av. San Martín 123',
          }),
        );
        expect(created['_id'], equals('pac_new'));
      },
    );

    test('updatePatient sends PUT /patients/:id with normalized fields and without dni/email/plan', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            '_id': 'pac_1',
            'firstName': 'Carlos',
            'lastName': 'Santoro',
          },
        });
      });

      final service = HttpPatientService(apiClient: client);
      await service.updatePatient(
        patientId: 'pac_1',
        patientData: {
          'name': 'Carlos Santoro',
          'dni': '12.345.678',
          'birth_date': '20/04/1985',
          'sex': 'Masculino',
          'phone': '2615551122',
          'email': 'carlos@vitalis.com',
          'address': 'Av. Colón 500',
          'plan': 'Particular',
        },
      );

      expect(captured.method, equals('PUT'));
      expect(captured.path, equals('/patients/pac_1'));
      expect(
        captured.data,
        equals({
          'firstName': 'Carlos',
          'lastName': 'Santoro',
          'birthDate': '1985-04-20',
          'gender': 'M',
          'phone': '2615551122',
          'address': 'Av. Colón 500',
        }),
      );
    });

    test('updateProfile throws UnsupportedError because patient profile is read-only', () {
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      final service = HttpPatientService(apiClient: client);

      expect(
        () => service.updateProfile(profileData: {'phone': '123456'}),
        throwsUnsupportedError,
      );
    });

    test(
      'getPatientById requests GET /patients/:id and unwraps data',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              '_id': 'pac_42',
              'firstName': 'Elena',
              'lastName': 'Rojas',
              'dni': '35111222',
            },
          });
        });

        final service = HttpPatientService(apiClient: client);
        final patient = await service.getPatientById(patientId: 'pac_42');

        expect(captured.method, equals('GET'));
        expect(captured.path, equals('/patients/pac_42'));
        expect(patient['_id'], equals('pac_42'));
        expect(patient['firstName'], equals('Elena'));
      },
    );

    test(
      'createPatient preserves explicit compound firstName and lastName and normalizes DD-MM-YYYY',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'data': {
              '_id': 'pac_new_2',
              'firstName': 'Juan Carlos',
              'lastName': 'De la Cruz',
            },
          }, statusCode: 201);
        });

        final service = HttpPatientService(apiClient: client);
        await service.createPatient(
          patientData: {
            'firstName': 'Juan Carlos',
            'lastName': 'De la Cruz',
            'dni': '30111222',
            'birth_date': '05-08-1990',
            'sex': 'Masculino',
            'phone': '2614001122',
            'address': 'Calle Falsa 123',
          },
        );

        expect(
          captured.data,
          equals({
            'dni': '30111222',
            'firstName': 'Juan Carlos',
            'lastName': 'De la Cruz',
            'birthDate': '1990-08-05',
            'gender': 'M',
            'phone': '2614001122',
            'address': 'Calle Falsa 123',
          }),
        );
      },
    );

    test(
      'createPatient throws normalized BadRequestException on 400 response',
      () async {
        final client = ApiClient(
          baseUrl: 'http://localhost:3000/api/v1',
          interceptors: [ErrorInterceptor()],
        );
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'fail',
            'statusCode': 400,
            'message': 'Last name is required',
          }, statusCode: 400);
        });

        final service = HttpPatientService(apiClient: client);

        expect(
          () => service.createPatient(
            patientData: {
              'firstName': 'Agus',
              'dni': '38492102',
              'birth_date': '10/05/2004',
              'sex': 'Masculino',
            },
          ),
          throwsA(
            isA<BadRequestException>().having(
              (e) => e.message,
              'message',
              'Last name is required',
            ),
          ),
        );
      },
    );
  });
}
