import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../services/auth_token_storage.dart';
import 'error_interceptor.dart';
import 'secure_logging_interceptor.dart';

/// Queued interceptor that attaches the JWT Bearer access token to protected
/// HTTP requests and transparently rotates expired tokens on 401 responses.
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    AuthTokenStorage? tokenStorage,
    FlutterSecureStorage? secureStorage,
    Future<String?> Function()? tokenProvider,
    Future<String?> Function()? onRefreshToken,
    void Function(int? expiresInSeconds)? onTokenExpiring,
    void Function()? onSessionExpired,
    Dio? retryDio,
    List<Interceptor>? retryInterceptors,
    this.tokenKey = defaultTokenKey,
  }) : _tokenStorage = tokenStorage,
       _secureStorage = secureStorage,
       _tokenProvider = tokenProvider,
       _onRefreshToken = onRefreshToken,
       _onTokenExpiring = onTokenExpiring,
       _onSessionExpired = onSessionExpired,
       _retryDio = retryDio,
       _retryInterceptors = retryInterceptors;

  static const String defaultTokenKey = 'auth_session_token';
  static const int tokenExpiringThresholdSeconds = 120;

  static const Set<(String method, String path)> publicEndpoints = {
    ('POST', '/auth/login'),
    ('POST', '/auth/register'),
    ('POST', '/auth/refresh'),
    ('GET', '/availability'),
    ('GET', '/health'),
  };

  final AuthTokenStorage? _tokenStorage;
  final FlutterSecureStorage? _secureStorage;
  final Future<String?> Function()? _tokenProvider;
  final Future<String?> Function()? _onRefreshToken;
  final void Function(int? expiresInSeconds)? _onTokenExpiring;
  final void Function()? _onSessionExpired;
  final Dio? _retryDio;
  final List<Interceptor>? _retryInterceptors;
  final String tokenKey;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (_isPublicEndpoint(options)) {
      handler.next(options);
      return;
    }

    final token = await _readAccessToken();
    if (token != null && token.isNotEmpty) {
      final remaining = extractJwtSecondsRemaining(token);
      if (remaining != null && remaining <= tokenExpiringThresholdSeconds) {
        _onTokenExpiring?.call(remaining > 0 ? remaining : 0);
      }
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final options = err.requestOptions;
    final alreadyRetried = options.extra['_retried'] == true;

    if (statusCode != 401 ||
        alreadyRetried ||
        _isPublicEndpoint(options) ||
        _onRefreshToken == null) {
      handler.next(err);
      return;
    }

    _onTokenExpiring?.call(0);

    final String? newAccessToken;
    try {
      newAccessToken = await _onRefreshToken();
    } catch (_) {
      await _tokenStorage?.clearTokens();
      _onSessionExpired?.call();
      handler.next(err);
      return;
    }

    if (newAccessToken == null || newAccessToken.isEmpty) {
      await _tokenStorage?.clearTokens();
      _onSessionExpired?.call();
      handler.next(err);
      return;
    }

    options.headers['Authorization'] = 'Bearer $newAccessToken';
    options.extra['_retried'] = true;

    final retryClient = createRetryClient(options);

    try {
      final response = await retryClient.fetch<dynamic>(options);
      handler.resolve(response);
    } on DioException catch (retryErr) {
      if (retryErr.response?.statusCode == 401) {
        await _tokenStorage?.clearTokens();
        _onSessionExpired?.call();
      }
      handler.next(retryErr);
    } catch (_) {
      handler.next(err);
    }
  }

  /// Builds the retry [Dio] client preserving logging and error normalization interceptors.
  @visibleForTesting
  Dio createRetryClient(RequestOptions options) {
    if (_retryDio != null) {
      return _retryDio;
    }
    final client = Dio(
      BaseOptions(
        baseUrl: options.baseUrl,
        connectTimeout: options.connectTimeout,
        receiveTimeout: options.receiveTimeout,
        sendTimeout: options.sendTimeout,
      ),
    );
    client.interceptors.addAll(
      _retryInterceptors ??
          <Interceptor>[SecureLoggingInterceptor(), ErrorInterceptor()],
    );
    return client;
  }

  bool _isPublicEndpoint(RequestOptions options) {
    final method = options.method.trim().toUpperCase();
    final path = _normalizePath(options.path);
    return publicEndpoints.contains((method, path));
  }

  static String _normalizePath(String rawPath) {
    final parsed = Uri.tryParse(rawPath.trim());
    var path = (parsed?.path ?? rawPath).trim();
    if (path.isEmpty) return '/';
    if (!path.startsWith('/')) {
      path = '/$path';
    }
    if (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    if (path == '/api/v1') {
      return '/';
    }
    if (path.startsWith('/api/v1/')) {
      path = path.substring('/api/v1'.length);
    }
    return path;
  }

  /// Returns remaining seconds until JWT `exp` claim, or `null` if unavailable.
  static int? extractJwtSecondsRemaining(String token, {DateTime? now}) {
    final parts = token.split('.');
    if (parts.length != 3) return null;
    try {
      final normalized = base64Url.normalize(parts[1]);
      final decoded = utf8.decode(base64Url.decode(normalized));
      final payload = jsonDecode(decoded);
      if (payload is! Map) return null;
      final exp = payload['exp'];
      if (exp is! num) return null;
      final expiresAt = DateTime.fromMillisecondsSinceEpoch(
        (exp * 1000).round(),
        isUtc: true,
      );
      final reference = (now ?? DateTime.now()).toUtc();
      return expiresAt.difference(reference).inSeconds;
    } catch (_) {
      return null;
    }
  }

  Future<String?> _readAccessToken() async {
    if (_tokenProvider != null) {
      return _tokenProvider();
    }
    if (_tokenStorage != null) {
      return _tokenStorage.readAccessToken();
    }
    if (_secureStorage != null) {
      return _secureStorage.read(key: tokenKey);
    }
    const defaultStorage = FlutterSecureStorage();
    return defaultStorage.read(key: tokenKey);
  }
}
