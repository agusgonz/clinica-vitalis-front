import 'dart:async';

import 'package:dio/dio.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../domain/events/clinical_events.dart';
import '../exceptions/api_exception.dart';

/// Interceptor that intercepts Dio errors and normalizes them into domain-specific [ApiException]s.
class ErrorInterceptor extends Interceptor {
  ErrorInterceptor({this.onUnauthorized, this.eventBus});

  final void Function()? onUnauthorized;
  final ClinicalEventBus? eventBus;

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final normalized = normalizeDioError(err);

    if (normalized is UnauthorizedException) {
      onUnauthorized?.call();
      eventBus?.emit(const SessionExpired());
    }

    final updatedError = err.copyWith(
      error: normalized,
      message: normalized.message,
    );

    handler.reject(updatedError);
  }

  static ApiException normalizeDioError(DioException err) {
    final statusCode = err.response?.statusCode;
    final responseData = err.response?.data;

    // Timeout errors (Dio timeout types or underlying TimeoutException)
    if (err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.error is TimeoutException) {
      return TimeoutNetworkException(
        statusCode: statusCode,
        data: responseData,
      );
    }

    // Network connection errors (Dio connectionError or underlying SocketException / Web XHR error)
    if (err.type == DioExceptionType.connectionError ||
        _isSocketOrNetworkError(err.error)) {
      return NetworkConnectionException(
        statusCode: statusCode,
        data: responseData,
      );
    }

    // HTTP status code errors
    if (statusCode != null) {
      final serverMessage = _extractServerMessage(responseData);
      final validationErrors = _extractValidationErrors(responseData);

      if (statusCode == 400 || statusCode == 422) {
        return BadRequestException(
          message:
              serverMessage ??
              (validationErrors.isNotEmpty
                  ? validationErrors
                        .map((e) => e['message']?.toString() ?? '')
                        .where((m) => m.isNotEmpty)
                        .join(' ')
                  : 'Invalid request data.'),
          statusCode: statusCode,
          data: responseData,
          errors: validationErrors,
        );
      }
      if (statusCode == 401) {
        return UnauthorizedException(
          message: serverMessage ?? 'Sesión expirada o credenciales inválidas.',
          data: responseData,
        );
      }
      if (statusCode == 403) {
        return ForbiddenException(
          message:
              serverMessage ?? 'No tienes permiso para acceder a este recurso.',
          data: responseData,
        );
      }
      if (statusCode == 404) {
        return NotFoundException(
          message: serverMessage ?? 'El recurso solicitado no fue encontrado.',
          data: responseData,
        );
      }
      if (statusCode == 409) {
        return ConflictException(
          message:
              serverMessage ??
              'The requested operation conflicts with existing data.',
          data: responseData,
        );
      }
      if (statusCode >= 500 && statusCode < 600) {
        return ServerException(
          message:
              serverMessage ??
              'Error interno en los servidores de Clínica Vitalis.',
          statusCode: statusCode,
          data: responseData,
        );
      }
    }

    // Default API exception
    final serverMessage =
        _extractServerMessage(responseData) ??
        err.message ??
        'Ocurrió un error inesperado de comunicación.';

    return ApiException(
      message: serverMessage,
      statusCode: statusCode,
      data: responseData,
    );
  }

  static bool _isSocketOrNetworkError(Object? error) {
    if (error == null) return false;
    final typeName = error.runtimeType.toString();
    if (typeName == 'SocketException' || typeName == 'HandshakeException') {
      return true;
    }
    final description = error.toString().toLowerCase();
    return description.contains('socketexception') ||
        description.contains('failed host lookup') ||
        description.contains('xmlhttprequest error');
  }

  static String? _extractServerMessage(dynamic responseData) {
    if (responseData is Map && responseData['message'] is String) {
      final message = (responseData['message'] as String).trim();
      if (message.isNotEmpty) return message;
    }
    return null;
  }

  static List<Map<String, dynamic>> _extractValidationErrors(
    dynamic responseData,
  ) {
    if (responseData is Map && responseData['errors'] is List) {
      return (responseData['errors'] as List)
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return const [];
  }
}
