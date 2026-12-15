import 'package:dio/dio.dart';
import 'package:talker_flutter/talker_flutter.dart';

import '../../../core/logging/app_logger.dart';

/// Dio interceptor that logs HTTP network traffic using Talker while sanitizing
/// sensitive authentication tokens and clinical/medical data (ADR-03).
class SecureLoggingInterceptor extends Interceptor {
  SecureLoggingInterceptor({Talker? talker})
    : _talker = talker ?? AppLogger.instance;

  final Talker _talker;

  static const List<String> sensitiveKeys = [
    'password',
    'contraseña',
    'token',
    'refreshtoken',
    'accesstoken',
    'authorization',
    'jwt',
    'metrics',
    'vitals',
    'soap',
    'subjective',
    'objective',
    'assessment',
    'diagnosis',
    'reasonforvisit',
    'subjetivo',
    'objetivo',
    'apreciacion',
    'plan',
    'motivoconsulta',
    'indicacionesplan',
    'diagnostico',
    'historia_clinica',
    'historialclinico',
    'encuentros',
    'problemasmedicos',
    'recetas',
    'presionsistolica',
    'presiondiastolica',
    'systolicbp',
    'diastolicbp',
    'dni',
    'email',
    'phone',
    'birthdate',
    'address',
  ];

  static const List<String> sensitiveQueryKeys = [...sensitiveKeys, 'search'];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    final sanitizedUri = sanitizeUri(options.uri);
    final sanitizedHeaders = sanitizeData(options.headers);
    final sanitizedData = sanitizeData(options.data);

    _talker.debug(
      '--> HTTP ${options.method} $sanitizedUri\n'
      'Headers: $sanitizedHeaders\n'
      'Body: $sanitizedData',
    );
    handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    final sanitizedUri = sanitizeUri(response.requestOptions.uri);
    final sanitizedResponse = sanitizeData(response.data);

    _talker.info(
      '<-- HTTP ${response.statusCode} ${response.requestOptions.method} $sanitizedUri\n'
      'Body: $sanitizedResponse',
    );
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final sanitizedUri = sanitizeUri(err.requestOptions.uri);
    _talker.error(
      '<-- HTTP ERROR ${err.response?.statusCode} ${err.requestOptions.method} $sanitizedUri: ${err.message}',
    );
    handler.next(err);
  }

  /// Redacts sensitive query parameters from [uri] while preserving safe ones.
  static String sanitizeUri(Uri uri) {
    if (!uri.hasQuery || uri.queryParametersAll.isEmpty) {
      return uri.toString();
    }

    final sanitizedPairs = <String>[];
    for (final entry in uri.queryParametersAll.entries) {
      final keyLower = entry.key.toLowerCase();
      final isSensitive = sensitiveQueryKeys.any((s) => keyLower.contains(s));
      if (isSensitive) {
        sanitizedPairs.add(
          '${Uri.encodeQueryComponent(entry.key)}=[REDACTED_SENSITIVE_DATA]',
        );
      } else {
        for (final value in entry.value) {
          sanitizedPairs.add(
            '${Uri.encodeQueryComponent(entry.key)}=${Uri.encodeQueryComponent(value)}',
          );
        }
      }
    }

    final base = uri
        .replace(queryParameters: const <String, String>{})
        .toString()
        .replaceAll(RegExp(r'\?$'), '');
    return '$base?${sanitizedPairs.join('&')}';
  }

  /// Sanitizes sensitive fields from maps, lists, and query parameters.
  static dynamic sanitizeData(dynamic data) {
    if (data is Map) {
      final sanitized = <String, dynamic>{};
      for (final entry in data.entries) {
        final keyLower = entry.key.toString().toLowerCase();
        if (sensitiveKeys.any((s) => keyLower.contains(s))) {
          sanitized[entry.key.toString()] = '[REDACTED_SENSITIVE_DATA]';
        } else {
          sanitized[entry.key.toString()] = sanitizeData(entry.value);
        }
      }
      return sanitized;
    } else if (data is List) {
      return data.map((item) => sanitizeData(item)).toList();
    }
    return data;
  }
}
