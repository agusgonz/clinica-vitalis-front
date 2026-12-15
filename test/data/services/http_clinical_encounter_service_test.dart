import 'dart:convert';
import 'dart:typed_data';

import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/services/http_clinical_encounter_service.dart';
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
  group('HttpClinicalEncounterService', () {
    test('createEncounter executes POST /encounters -> /vitals -> /soap with Swagger fields', () async {
      final captured = <RequestOptions>[];
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured.add(options);
        if (options.path == '/encounters') {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'data': {
              '_id': 'enc_1',
              'patientId': 'pac_1',
              'appointmentId': 'appt_1',
              'reasonForVisit': 'Control cardiológico',
            },
          }, statusCode: 201);
        }
        if (options.path == '/encounters/enc_1/vitals') {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              '_id': 'enc_1',
              'vitals': {
                'systolicBP': 120,
                'diastolicBP': 80,
                'weight': 70.5,
                'temperature': 36.6,
              },
            },
          });
        }
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            '_id': 'enc_1',
            'soap': {
              'subjective': 'Sin síntomas',
              'objective': 'Normal',
              'assessment': 'Estable',
              'plan': 'Control anual',
            },
          },
        });
      });

      final service = HttpClinicalEncounterService(apiClient: client);
      final created = await service.createEncounter(
        encounterData: {
          'patient_id': 'pac_1',
          'professional_id': 'prac_1',
          'appointment_id': 'appt_1',
          'doctor_name': 'Dr. René Favaloro',
          'specialty': 'Cardiología',
          'reason': 'Control cardiológico',
          'vitals': {
            'systolic_pressure': 120,
            'diastolic_pressure': 80,
            'weight': 70.5,
            'temperature': 36.6,
          },
          'soap': {
            'subjective': 'Sin síntomas',
            'objective': 'Normal',
            'assessment': 'Estable',
            'plan': 'Control anual',
          },
        },
      );

      expect(captured, hasLength(3));
      expect(captured[0].method, equals('POST'));
      expect(captured[0].path, equals('/encounters'));
      expect(
        captured[0].data,
        equals({
          'appointmentId': 'appt_1',
          'patientId': 'pac_1',
          'practitionerId': 'prac_1',
          'reasonForVisit': 'Control cardiológico',
        }),
      );

      expect(captured[1].method, equals('POST'));
      expect(captured[1].path, equals('/encounters/enc_1/vitals'));
      expect(
        captured[1].data,
        equals({
          'systolicBP': 120,
          'diastolicBP': 80,
          'weight': 70.5,
          'temperature': 36.6,
        }),
      );

      expect(captured[2].method, equals('POST'));
      expect(captured[2].path, equals('/encounters/enc_1/soap'));
      expect(
        captured[2].data,
        equals({
          'subjective': 'Sin síntomas',
          'objective': 'Normal',
          'assessment': 'Estable',
          'plan': 'Control anual',
        }),
      );

      expect(created['_id'], equals('enc_1'));
      expect(created['vitals']['systolicBP'], equals(120));
      expect(created['soap']['plan'], equals('Control anual'));
    });

    test('getEncounters queries GET /encounters with patientId', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': [
            {'_id': 'enc_1', 'patientId': 'pac_1', 'reasonForVisit': 'Control'},
          ],
        });
      });

      final service = HttpClinicalEncounterService(apiClient: client);
      final list = await service.getEncounters(patientId: 'pac_1');

      expect(captured.method, equals('GET'));
      expect(captured.path, equals('/encounters'));
      expect(captured.queryParameters['patientId'], equals('pac_1'));
      expect(captured.queryParameters['limit'], equals(50));
      expect(list, hasLength(1));
      expect(list.first['_id'], equals('enc_1'));
    });

    test('getEncounters unwraps nested encounters list and omits patientId when blank', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'encounters': [
              {'_id': 'enc_nested_1', 'reasonForVisit': 'Seguimiento'},
            ],
            'total': 1,
          },
        });
      });

      final service = HttpClinicalEncounterService(apiClient: client);
      final list = await service.getEncounters(patientId: '   ');

      expect(captured.queryParameters.containsKey('patientId'), isFalse);
      expect(captured.queryParameters['limit'], equals(50));
      expect(list.single['_id'], equals('enc_nested_1'));
    });

    test(
      'getEncounters forwards practitionerId and date filters when provided',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {'_id': 'enc_doc_1', 'reasonForVisit': 'Guardia'},
            ],
          });
        });

        final service = HttpClinicalEncounterService(apiClient: client);
        final list = await service.getEncounters(
          practitionerId: 'doc_1',
          date: '2026-11-10',
        );

        expect(captured.path, equals('/encounters'));
        expect(captured.queryParameters['practitionerId'], equals('doc_1'));
        expect(captured.queryParameters['date'], equals('2026-11-10'));
        expect(captured.queryParameters.containsKey('patientId'), isFalse);
        expect(list.single['_id'], equals('enc_doc_1'));
      },
    );

    test(
      'createEncounter throws StateError when /encounters omits encounter ID',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 201,
            'data': {'patientId': 'pac_1'},
          }, statusCode: 201);
        });

        final service = HttpClinicalEncounterService(apiClient: client);
        expect(
          () => service.createEncounter(
            encounterData: {'patientId': 'pac_1', 'reason': 'Control'},
          ),
          throwsStateError,
        );
      },
    );

    test(
      'unwraps HTTP errors into ApiException via ErrorInterceptor',
      () async {
        final client = ApiClient(
          baseUrl: 'http://localhost:3000/api/v1',
          interceptors: [ErrorInterceptor()],
        );
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'fail',
            'statusCode': 403,
            'message': 'Forbidden access',
          }, statusCode: 403);
        });

        final service = HttpClinicalEncounterService(apiClient: client);

        await expectLater(
          service.getEncounters(patientId: 'pac_1'),
          throwsA(isA<ForbiddenException>()),
        );
        await expectLater(
          service.createEncounter(
            encounterData: {'patientId': 'pac_1', 'reason': 'Control'},
          ),
          throwsA(isA<ForbiddenException>()),
        );
      },
    );
  });
}
