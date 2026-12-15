import 'package:clinica_vitalis_app/core/logging/app_logger.dart';
import 'package:clinica_vitalis_app/data/network/interceptors/secure_logging_interceptor.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:talker_flutter/talker_flutter.dart';

class _TestRequestHandler extends RequestInterceptorHandler {
  RequestOptions? nextOptions;

  @override
  void next(RequestOptions requestOptions) {
    nextOptions = requestOptions;
  }
}

class _TestResponseHandler extends ResponseInterceptorHandler {
  Response? nextResponse;

  @override
  void next(Response response) {
    nextResponse = response;
  }
}

class _TestErrorHandler extends ErrorInterceptorHandler {
  DioException? nextError;

  @override
  void next(DioException err) {
    nextError = err;
  }
}

void main() {
  group('SecureLoggingInterceptor', () {
    test('sanitizeData ofusca campos sensibles como passwords, tokens y datos clinicos', () {
      final input = {
        'id': 'pac_123',
        'name': 'Juan Pérez',
        'password': 'super_secret_password',
        'auth_token': 'eyJh...xyz',
        'diagnostico': 'Hipertensión grado 2',
        'metrics': [
          {'label': 'Presión', 'value': '140/90'},
        ],
      };

      final sanitized =
          SecureLoggingInterceptor.sanitizeData(input) as Map<String, dynamic>;

      expect(sanitized['id'], equals('pac_123'));
      expect(sanitized['name'], equals('Juan Pérez'));
      expect(sanitized['password'], equals('[REDACTED_SENSITIVE_DATA]'));
      expect(sanitized['auth_token'], equals('[REDACTED_SENSITIVE_DATA]'));
      expect(sanitized['diagnostico'], equals('[REDACTED_SENSITIVE_DATA]'));
      expect(sanitized['metrics'], equals('[REDACTED_SENSITIVE_DATA]'));
    });

    test(
      'sanitizeData preserva datos no sensibles en estructuras anidadas',
      () {
        final input = {
          'doctor': {
            'id': 'doc_1',
            'name': 'Dr. Gómez',
            'specialty': 'Cardiología',
          },
          'status': 'confirmed',
        };

        final sanitized = SecureLoggingInterceptor.sanitizeData(
          input,
        ) as Map<String, dynamic>;

        expect(sanitized['doctor']['name'], equals('Dr. Gómez'));
        expect(sanitized['doctor']['specialty'], equals('Cardiología'));
        expect(sanitized['status'], equals('confirmed'));
      },
    );

    test(
      'onRequest, onResponse y onError procesan llamadas registrando en Talker',
      () {
        final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
        final interceptor = SecureLoggingInterceptor(talker: talker);

        final options = RequestOptions(
          path: '/citas',
          headers: {'Authorization': 'Bearer 12345'},
          data: {'motivo': 'Consulta general'},
        );
        final reqHandler = _TestRequestHandler();
        interceptor.onRequest(options, reqHandler);
        expect(reqHandler.nextOptions, isNotNull);

        final response = Response(
          requestOptions: options,
          statusCode: 200,
          data: {'success': true},
        );
        final resHandler = _TestResponseHandler();
        interceptor.onResponse(response, resHandler);
        expect(resHandler.nextResponse, isNotNull);

        final error = DioException(
          requestOptions: options,
          message: 'Timeout error',
        );
        final errHandler = _TestErrorHandler();
        interceptor.onError(error, errHandler);
        expect(errHandler.nextError, isNotNull);
      },
    );

    test('sanitizeData redacts backend clinical and refresh token fields', () {
      final input = {
        'refreshToken': 'refresh_abc',
        'dni': '12345678',
        'soap': {'subjetivo': 'Cefalea', 'plan': 'Paracetamol'},
        'encuentros': [
          {'motivoConsulta': 'Control'},
        ],
        'problemasMedicos': [
          {'titulo': 'Hipertension'},
        ],
      };

      final sanitized =
          SecureLoggingInterceptor.sanitizeData(input) as Map<String, dynamic>;

      expect(sanitized['refreshToken'], equals('[REDACTED_SENSITIVE_DATA]'));
      expect(sanitized['dni'], equals('[REDACTED_SENSITIVE_DATA]'));
      expect(sanitized['soap'], equals('[REDACTED_SENSITIVE_DATA]'));
      expect(sanitized['encuentros'], equals('[REDACTED_SENSITIVE_DATA]'));
      expect(
        sanitized['problemasMedicos'],
        equals('[REDACTED_SENSITIVE_DATA]'),
      );
    });

    test('sanitizeData redacts English Swagger PII and clinical fields', () {
      final input = {
        'email': 'maria@vitalis.com',
        'phone': '+54 261 555 0100',
        'birthDate': '1990-05-14',
        'address': 'Av. San Martin 1250',
        'password': 'Secret123!',
        'accessToken': 'jwt_access',
        'refreshToken': 'jwt_refresh',
        'reasonForVisit': 'Dolor precordial',
        'subjective': 'Paciente refiere cefalea',
        'objective': 'PA 130/80',
        'assessment': 'Hipertension controlada',
        'plan': 'Control en 30 dias',
        'diagnosis': 'I10',
        'status': 'booked',
      };

      final sanitized =
          SecureLoggingInterceptor.sanitizeData(input) as Map<String, dynamic>;

      for (final key in input.keys.where((k) => k != 'status')) {
        expect(
          sanitized[key],
          equals('[REDACTED_SENSITIVE_DATA]'),
          reason: '$key should be redacted',
        );
      }
      expect(sanitized['status'], equals('booked'));
    });

    test(
      'sanitizeUri redacts sensitive query parameters and keeps safe ones',
      () {
        final uri = Uri.parse(
          'http://localhost:3000/api/v1/patients?dni=38492102&search=Gonzalez&token=jwt123&limit=20',
        );

        final sanitized = SecureLoggingInterceptor.sanitizeUri(uri);

        expect(sanitized, contains('dni=[REDACTED_SENSITIVE_DATA]'));
        expect(sanitized, contains('search=[REDACTED_SENSITIVE_DATA]'));
        expect(sanitized, contains('token=[REDACTED_SENSITIVE_DATA]'));
        expect(sanitized, contains('limit=20'));
        expect(sanitized, isNot(contains('38492102')));
        expect(sanitized, isNot(contains('Gonzalez')));
        expect(sanitized, isNot(contains('jwt123')));
      },
    );

    test('onRequest logs sanitized query parameters to Talker', () {
      final talker = Talker(settings: TalkerSettings(useConsoleLogs: false));
      final interceptor = SecureLoggingInterceptor(talker: talker);

      final options = RequestOptions(
        baseUrl: 'http://localhost:3000/api/v1',
        path: '/patients',
        queryParameters: {'dni': '38492102', 'limit': 10},
      );
      interceptor.onRequest(options, _TestRequestHandler());

      final logMessage = talker.history.last.generateTextMessage();
      expect(logMessage, contains('dni=[REDACTED_SENSITIVE_DATA]'));
      expect(logMessage, contains('limit=10'));
      expect(logMessage, isNot(contains('38492102')));
    });

    test('AppLogger restricts console logs to kDebugMode', () {
      expect(AppLogger.instance.settings.useConsoleLogs, equals(kDebugMode));
    });
  });
}
