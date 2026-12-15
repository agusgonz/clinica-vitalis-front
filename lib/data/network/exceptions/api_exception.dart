/// Base class for all API and network-related exceptions in Clínica Vitalis.
class ApiException implements Exception {
  const ApiException({required this.message, this.statusCode, this.data});

  final String message;
  final int? statusCode;
  final dynamic data;

  @override
  String toString() =>
      'ApiException(statusCode: $statusCode, message: $message)';
}

/// 400 Bad Request / 422 Unprocessable Entity - Validation or input errors.
class BadRequestException extends ApiException {
  const BadRequestException({
    super.message = 'Invalid request data.',
    super.statusCode = 400,
    super.data,
    this.errors = const [],
  });

  final List<Map<String, dynamic>> errors;
}

/// 401 Unauthorized - Session expired or invalid token.
class UnauthorizedException extends ApiException {
  const UnauthorizedException({
    super.message = 'Sesión expirada o credenciales inválidas.',
    super.statusCode = 401,
    super.data,
  });
}

/// 403 Forbidden - Role or permission restriction.
class ForbiddenException extends ApiException {
  const ForbiddenException({
    super.message = 'No tienes permiso para acceder a este recurso.',
    super.statusCode = 403,
    super.data,
  });
}

/// 404 Not Found - Requested resource does not exist.
class NotFoundException extends ApiException {
  const NotFoundException({
    super.message = 'El recurso solicitado no fue encontrado.',
    super.statusCode = 404,
    super.data,
  });
}

/// 409 Conflict - Duplicate entity or concurrent appointment slot collision.
class ConflictException extends ApiException {
  const ConflictException({
    super.message = 'The requested operation conflicts with existing data.',
    super.statusCode = 409,
    super.data,
  });
}

/// 500+ Internal Server Error.
class ServerException extends ApiException {
  const ServerException({
    super.message = 'Error interno en los servidores de Clínica Vitalis.',
    super.statusCode = 500,
    super.data,
  });
}

/// No internet or connection error.
class NetworkConnectionException extends ApiException {
  const NetworkConnectionException({
    super.message = 'Sin conexión a internet. Verifica tu conectividad.',
    super.statusCode,
    super.data,
  });
}

/// Timeout error during connection, send, or receive.
class TimeoutNetworkException extends ApiException {
  const TimeoutNetworkException({
    super.message =
        'El servidor tardó demasiado en responder (Tiempo de espera agotado).',
    super.statusCode,
    super.data,
  });
}

/// Domain/network exception for authentication and registration failures.
class AuthException extends ApiException {
  const AuthException(String message, {this.code, super.statusCode, super.data})
    : super(message: message);

  /// Technical or semantic error code (e.g., 'INVALID_CREDENTIALS', 'ROLE_MISMATCH').
  final String? code;

  @override
  String toString() => 'AuthException($code): $message';
}
