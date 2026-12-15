import 'dart:convert';
import 'dart:typed_data';

import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/services/http_medical_history_service.dart';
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
  group('HttpMedicalHistoryService', () {
    test('getRecords calls GET /patients/me/medical-history and tags encounters and prescriptions', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'patient': {'_id': 'pac_1'},
            'encounters': [
              {
                '_id': 'enc_1',
                'reasonForVisit': 'Control clínico anual',
                'date': '2026-07-10T10:30:00.000Z',
              },
            ],
            'medicalProblems': [],
            'prescriptions': [
              {
                'encounterId': 'enc_1',
                'date': '2026-07-10T10:30:00.000Z',
                'practitioner': 'Dr. René Favaloro',
                'reasonForVisit': 'Control clínico anual',
                'planInstructions': 'Enalapril 10mg diario',
              },
            ],
          },
        });
      });

      final service = HttpMedicalHistoryService(apiClient: client);
      final records = await service.getRecords();

      expect(captured.method, equals('GET'));
      expect(captured.path, equals('/patients/me/medical-history'));
      expect(records, hasLength(2));
      expect(records[0]['record_type'], equals('encounter'));
      expect(records[0]['_id'], equals('enc_1'));
      expect(records[1]['record_type'], equals('prescription'));
      expect(records[1]['planInstructions'], equals('Enalapril 10mg diario'));
    });

    test('getMedicalHistory calls GET /patients/me/medical-history and returns unwrapped map', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'encounters': [
              {'_id': 'enc_1', 'reasonForVisit': 'Control clínico'},
            ],
            'medicalProblems': [
              {'_id': 'prob_1', 'title': 'Hipertensión', 'category': 'chronic'},
            ],
            'prescriptions': [
              {'encounterId': 'enc_1', 'planInstructions': 'Enalapril 10mg'},
            ],
          },
        });
      });

      final service = HttpMedicalHistoryService(apiClient: client);
      final history = await service.getMedicalHistory();

      expect(captured.method, equals('GET'));
      expect(captured.path, equals('/patients/me/medical-history'));
      expect(history['encounters'], hasLength(1));
      expect(history['medicalProblems'], hasLength(1));
      expect(history['prescriptions'], hasLength(1));
    });

    test(
      'getLatestEncounter selects the most recent encounter by date',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              'encounters': [
                {
                  '_id': 'enc_old',
                  'reasonForVisit': 'Older visit',
                  'date': '2026-05-01T10:00:00.000Z',
                },
                {
                  '_id': 'enc_latest',
                  'reasonForVisit': 'Latest visit',
                  'date': '2026-08-15T14:30:00.000Z',
                },
              ],
            },
          });
        });

        final service = HttpMedicalHistoryService(apiClient: client);
        final latest = await service.getLatestEncounter();

        expect(latest, isNotNull);
        expect(latest!['_id'], equals('enc_latest'));
        expect(latest['reasonForVisit'], equals('Latest visit'));
      },
    );

    test('getLatestEncounter returns null when encounters is empty', () async {
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'encounters': <dynamic>[],
            'medicalProblems': <dynamic>[],
            'prescriptions': <dynamic>[],
          },
        });
      });

      final service = HttpMedicalHistoryService(apiClient: client);
      final latest = await service.getLatestEncounter();

      expect(latest, isNull);
    });

    test(
      'unwraps HTTP 403 as ForbiddenException via ErrorInterceptor',
      () async {
        final client = ApiClient(
          baseUrl: 'http://localhost:3000/api/v1',
          interceptors: [ErrorInterceptor()],
        );
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'fail',
            'statusCode': 403,
            'message': 'Forbidden access: required roles [patient]',
          }, statusCode: 403);
        });

        final service = HttpMedicalHistoryService(apiClient: client);

        await expectLater(
          service.getRecords(),
          throwsA(isA<ForbiddenException>()),
        );
        await expectLater(
          service.getLatestEncounter(),
          throwsA(isA<ForbiddenException>()),
        );
      },
    );
  });
}
