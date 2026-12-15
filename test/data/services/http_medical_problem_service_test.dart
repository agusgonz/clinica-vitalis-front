import 'dart:convert';
import 'dart:typed_data';

import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/services/http_medical_problem_service.dart';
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
  group('HttpMedicalProblemService', () {
    test('getProblems calls GET /patients/me/medical-history and returns medicalProblems', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {
            'patient': {'_id': 'pac_1'},
            'medicalProblems': [
              {
                '_id': 'prob_1',
                'patientId': 'pac_1',
                'title': 'Hipertensión Arterial Primaria',
                'category': 'chronic',
                'diagnosisDate': '2024-05-10T09:00:00.000Z',
                'isActive': true,
              },
            ],
          },
        });
      });

      final service = HttpMedicalProblemService(apiClient: client);
      final problems = await service.getProblems();

      expect(captured.method, equals('GET'));
      expect(captured.path, equals('/patients/me/medical-history'));
      expect(problems, hasLength(1));
      expect(problems.first['_id'], equals('prob_1'));
      expect(problems.first['category'], equals('chronic'));
    });

    test(
      'getProblems returns empty list when medicalProblems is absent',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': {
              'patient': {'_id': 'pac_1'},
            },
          });
        });

        final service = HttpMedicalProblemService(apiClient: client);
        final problems = await service.getProblems();

        expect(problems, isEmpty);
      },
    );

    test(
      'getProblems with patientId calls GET /patients/:id/medical-problems',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {
                '_id': 'prob_2',
                'patientId': 'pac_1',
                'title': 'Asma',
                'category': 'chronic',
                'isActive': true,
              },
            ],
          });
        });

        final service = HttpMedicalProblemService(apiClient: client);
        final problems = await service.getProblems(patientId: 'pac_1');

        expect(captured.method, equals('GET'));
        expect(captured.path, equals('/patients/pac_1/medical-problems'));
        expect(problems, hasLength(1));
        expect(problems.first['title'], equals('Asma'));
      },
    );

    test(
      'getProblems passes category and isActive query parameters when provided',
      () async {
        late RequestOptions captured;
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse({
            'status': 'success',
            'statusCode': 200,
            'data': [
              {
                '_id': 'prob_3',
                'patientId': 'pac_1',
                'title': 'Otitis',
                'category': 'acute',
                'isActive': true,
              },
            ],
          });
        });

        final service = HttpMedicalProblemService(apiClient: client);
        final problems = await service.getProblems(
          patientId: 'pac_1',
          category: 'acute',
          isActive: true,
        );

        expect(captured.method, equals('GET'));
        expect(captured.path, equals('/patients/pac_1/medical-problems'));
        expect(captured.queryParameters['category'], equals('acute'));
        expect(captured.queryParameters['isActive'], isTrue);
        expect(problems, hasLength(1));
      },
    );

    test('createProblem posts camelCase payload to POST /patients/:id/medical-problems', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 201,
          'data': {
            '_id': 'prob_new',
            'patientId': 'pac_1',
            'title': 'Cefalea',
            'category': 'acute',
            'encounterId': 'enc_1',
            'isActive': true,
          },
        }, statusCode: 201);
      });

      final service = HttpMedicalProblemService(apiClient: client);
      final created = await service.createProblem(
        problemData: {
          'patientId': 'pac_1',
          'title': 'Cefalea',
          'category': 'acute',
          'encounterId': 'enc_1',
        },
      );

      expect(captured.method, equals('POST'));
      expect(captured.path, equals('/patients/pac_1/medical-problems'));
      expect(
        captured.data,
        equals({
          'title': 'Cefalea',
          'category': 'acute',
          'encounterId': 'enc_1',
        }),
      );
      expect(created['_id'], equals('prob_new'));
    });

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

        final service = HttpMedicalProblemService(apiClient: client);

        await expectLater(
          service.getProblems(patientId: 'pac_1'),
          throwsA(isA<ForbiddenException>()),
        );
        await expectLater(
          service.createProblem(
            problemData: {
              'patientId': 'pac_1',
              'title': 'Cefalea',
              'category': 'acute',
            },
          ),
          throwsA(isA<ForbiddenException>()),
        );
      },
    );
  });
}
