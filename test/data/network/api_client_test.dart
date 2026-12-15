import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ApiClient', () {
    test('configura opciones base por defecto correctamente', () {
      final client = ApiClient();

      expect(client.dio.options.baseUrl, equals(ApiClient.defaultBaseUrl));
      expect(
        client.dio.options.connectTimeout,
        equals(const Duration(seconds: 10)),
      );
      expect(
        client.dio.options.receiveTimeout,
        equals(const Duration(seconds: 10)),
      );
      expect(
        client.dio.options.sendTimeout,
        equals(const Duration(seconds: 10)),
      );
      expect(
        client.dio.options.headers['Content-Type'],
        equals('application/json'),
      );
      expect(client.dio.options.headers['Accept'], equals('application/json'));
    });

    test('permite sobreescribir baseUrl y agregar interceptores', () {
      final customInterceptor = QueuedInterceptorsWrapper();
      final client = ApiClient(
        baseUrl: 'https://staging.clinicavitalis.com/api/v1',
        interceptors: [customInterceptor],
      );

      expect(
        client.dio.options.baseUrl,
        equals('https://staging.clinicavitalis.com/api/v1'),
      );
      expect(client.dio.interceptors.contains(customInterceptor), isTrue);
    });

    test('addInterceptor agrega interceptor a la lista de Dio', () {
      final client = ApiClient();
      final interceptor = LogInterceptor();

      client.addInterceptor(interceptor);

      expect(client.dio.interceptors.contains(interceptor), isTrue);
    });

    test(
      'defaultBaseUrl apunta a http://localhost:3000/api/v1 por defecto',
      () {
        expect(
          ApiClient.defaultBaseUrl,
          equals('http://localhost:3000/api/v1'),
        );
      },
    );

    test('unwrapData extracts data field from ApiResponse envelope', () {
      final envelope = {
        'status': 'success',
        'statusCode': 200,
        'message': 'Operación exitosa',
        'data': {'id': '123'},
      };

      expect(ApiClient.unwrapData(envelope), equals({'id': '123'}));
      expect(ApiClient.unwrapData({'raw': true}), equals({'raw': true}));
    });

    test('unwrapList extracts list items from ApiResponse envelope', () {
      final envelope = {
        'status': 'success',
        'statusCode': 200,
        'data': [
          {'_id': '1'},
          {'_id': '2'},
        ],
      };

      final list = ApiClient.unwrapList(envelope);
      expect(list, hasLength(2));
      expect(list[0]['_id'], equals('1'));
      expect(ApiClient.unwrapList({'data': null}), isEmpty);
    });
  });
}
