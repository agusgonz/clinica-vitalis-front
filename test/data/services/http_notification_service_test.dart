import 'dart:convert';
import 'dart:typed_data';

import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/error_interceptor.dart';
import 'package:clinica_vitalis_app/data/services/http_notification_service.dart';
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
  group('HttpNotificationService', () {
    test(
      'getNotifications returns empty list and markAsRead succeeds',
      () async {
        final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
        final service = HttpNotificationService(apiClient: client);

        expect(await service.getNotifications(), isEmpty);
        expect(
          await service.markAsRead('n1'),
          equals({'id': 'n1', 'is_read': true}),
        );
      },
    );

    test('registerDeviceToken posts token and normalized device to POST /notifications/fcm-token', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({
          'status': 'success',
          'statusCode': 200,
          'data': {'registered': true},
        });
      });

      final service = HttpNotificationService(apiClient: client);
      final res = await service.registerDeviceToken(
        'fcm_abc_123',
        device: 'Android',
      );

      expect(captured.method, equals('POST'));
      expect(captured.path, equals('/notifications/fcm-token'));
      expect(
        captured.data,
        equals({'token': 'fcm_abc_123', 'device': 'android'}),
      );
      expect(res, equals({'registered': true}));
    });

    test('registerDeviceToken falls back to unknown when device is omitted or unrecognized', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({'status': 'success', 'statusCode': 200});
      });

      final service = HttpNotificationService(apiClient: client);
      await service.registerDeviceToken('fcm_xyz', device: 'desktop');

      expect(captured.data, equals({'token': 'fcm_xyz', 'device': 'unknown'}));
    });

    test('unregisterDeviceToken sends DELETE /notifications/fcm-token with token payload', () async {
      late RequestOptions captured;
      final client = ApiClient(baseUrl: 'http://localhost:3000/api/v1');
      client.dio.httpClientAdapter = _FakeHttpClientAdapter((options) async {
        captured = options;
        return _jsonResponse({'status': 'success', 'statusCode': 200});
      });

      final service = HttpNotificationService(apiClient: client);
      await service.unregisterDeviceToken(token: 'fcm_abc_123');

      expect(captured.method, equals('DELETE'));
      expect(captured.path, equals('/notifications/fcm-token'));
      expect(captured.data, equals({'token': 'fcm_abc_123'}));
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
            'statusCode': 500,
            'message': 'Internal error',
          }, statusCode: 500);
        });

        final service = HttpNotificationService(apiClient: client);

        await expectLater(
          service.registerDeviceToken('fcm_abc_123', device: 'android'),
          throwsA(isA<ServerException>()),
        );
        await expectLater(
          service.unregisterDeviceToken(token: 'fcm_abc_123'),
          throwsA(isA<ServerException>()),
        );
      },
    );
  });
}
