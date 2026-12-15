import 'package:dio/dio.dart';

import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';

/// Stateless authentication service contract matching the Clínica Vitalis REST API.
abstract interface class IAuthService {
  /// Authenticates a user via email and password (`POST /auth/login`).
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  });

  /// Registers a new patient account (`POST /auth/register`).
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String dni,
    required String firstName,
    required String lastName,
    required String birthDate,
    required String gender,
    String? phone,
    String? address,
  });

  /// Rotates the active session token pair (`POST /auth/refresh`).
  Future<Map<String, dynamic>> refreshTokens({required String refreshToken});

  /// Fetches the authenticated user and linked profile (`GET /auth/me`).
  Future<Map<String, dynamic>> getCurrentUser();

  /// Revokes the active refresh token on the server (`POST /auth/logout`).
  Future<void> logout({String? refreshToken});
}

/// Stateless HTTP implementation of [IAuthService] backed by [ApiClient].
class HttpAuthService implements IAuthService {
  const HttpAuthService({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  @override
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    try {
      final response = await _apiClient.dio.post<dynamic>(
        '/auth/login',
        data: {'email': email.trim().toLowerCase(), 'password': password},
      );
      return _unwrapMap(response.data);
    } on DioException catch (e) {
      throw _mapAuthError(e, defaultCode: 'LOGIN_FAILED');
    }
  }

  @override
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String dni,
    required String firstName,
    required String lastName,
    required String birthDate,
    required String gender,
    String? phone,
    String? address,
  }) async {
    final cleanDni = dni.replaceAll(RegExp(r'[^0-9]'), '');
    final payload = <String, dynamic>{
      'email': email.trim().toLowerCase(),
      'password': password,
      'dni': cleanDni,
      'firstName': firstName.trim(),
      'lastName': lastName.trim(),
      'birthDate': birthDate.trim(),
      'gender': gender.trim(),
      if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
      if (address != null && address.trim().isNotEmpty)
        'address': address.trim(),
    };

    try {
      final response = await _apiClient.dio.post<dynamic>(
        '/auth/register',
        data: payload,
      );
      return _unwrapMap(response.data);
    } on DioException catch (e) {
      throw _mapAuthError(e, defaultCode: 'REGISTER_FAILED');
    }
  }

  @override
  Future<Map<String, dynamic>> refreshTokens({
    required String refreshToken,
  }) async {
    try {
      final response = await _apiClient.dio.post<dynamic>(
        '/auth/refresh',
        data: {'refreshToken': refreshToken},
      );
      return _unwrapMap(response.data);
    } on DioException catch (e) {
      throw _mapAuthError(e, defaultCode: 'REFRESH_FAILED');
    }
  }

  @override
  Future<Map<String, dynamic>> getCurrentUser() async {
    try {
      final response = await _apiClient.dio.get<dynamic>('/auth/me');
      return _unwrapMap(response.data);
    } on DioException catch (e) {
      throw _mapAuthError(e, defaultCode: 'ME_FAILED');
    }
  }

  @override
  Future<void> logout({String? refreshToken}) async {
    try {
      await _apiClient.dio.post<dynamic>(
        '/auth/logout',
        data: refreshToken != null && refreshToken.isNotEmpty
            ? {'refreshToken': refreshToken}
            : const <String, dynamic>{},
        options: refreshToken != null && refreshToken.isNotEmpty
            ? Options(headers: {'x-refresh-token': refreshToken})
            : null,
      );
    } on DioException catch (e) {
      throw _mapAuthError(e, defaultCode: 'LOGOUT_FAILED');
    }
  }

  Map<String, dynamic> _unwrapMap(dynamic responseData) {
    final unwrapped = ApiClient.unwrapData(responseData);
    if (unwrapped is Map<String, dynamic>) {
      return unwrapped;
    }
    if (unwrapped is Map) {
      return Map<String, dynamic>.from(unwrapped);
    }
    throw const AuthException(
      'Unexpected authentication response format.',
      code: 'INVALID_RESPONSE',
    );
  }

  Exception _mapAuthError(DioException error, {required String defaultCode}) {
    final inner = error.error;
    if (inner is NetworkConnectionException ||
        inner is TimeoutNetworkException) {
      return inner as ApiException;
    }
    if (inner is UnauthorizedException) {
      return AuthException(inner.message, code: 'INVALID_CREDENTIALS');
    }
    if (inner is ConflictException) {
      return AuthException(inner.message, code: 'CONFLICT');
    }
    if (inner is BadRequestException) {
      return AuthException(inner.message, code: 'VALIDATION_ERROR');
    }
    if (inner is ApiException) {
      return AuthException(inner.message, code: defaultCode);
    }
    return AuthException(
      error.message ?? 'Unexpected network error.',
      code: defaultCode,
    );
  }
}
