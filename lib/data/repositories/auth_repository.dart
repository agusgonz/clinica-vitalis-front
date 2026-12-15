import 'dart:async';

import '../../domain/events/auth_events.dart';
import '../../domain/models/auth_user.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/auth_interceptor.dart';
import '../services/auth_token_storage.dart';
import '../services/http_auth_service.dart';

/// Repository coordinating authentication, session persistence, and token rotation.
class AuthRepository {
  AuthRepository({
    required IAuthService service,
    AuthTokenStorage? tokenStorage,
    StreamController<AuthEvent>? eventController,
  }) : _service = service,
       _tokenStorage = tokenStorage ?? SecureAuthTokenStorage(),
       _eventController =
           eventController ?? StreamController<AuthEvent>.broadcast();

  final IAuthService _service;
  final AuthTokenStorage _tokenStorage;
  final StreamController<AuthEvent> _eventController;

  /// Reactive stream of session lifecycle events.
  Stream<AuthEvent> get events => _eventController.stream;

  AuthUser? _currentUser;
  String? _accessToken;

  bool get isAuthenticated => _currentUser != null && _accessToken != null;
  AuthUser? get currentUser => _currentUser;
  String? get token => _accessToken;

  /// Emits an event on the session lifecycle stream.
  void emitEvent(AuthEvent event) {
    if (!_eventController.isClosed) {
      _eventController.add(event);
    }
  }

  /// Emits [TokenExpiringEvent] when the active access token is near expiry.
  void notifyTokenExpiring({int? expiresInSeconds}) {
    emitEvent(TokenExpiringEvent(expiresInSeconds: expiresInSeconds));
  }

  /// Emits [SessionExpiredEvent] when the active session cannot be renewed.
  void notifySessionExpired({String? message}) {
    emitEvent(
      message != null
          ? SessionExpiredEvent(message: message)
          : const SessionExpiredEvent(),
    );
  }

  /// Closes the StreamController at the end of the lifecycle.
  void dispose() {
    _eventController.close();
  }

  /// Signs in with [email] and [password] and persists the issued token pair.
  Future<AuthUser> login({
    required String email,
    required String password,
    UserRole? expectedRole,
  }) async {
    final raw = await _service.login(email: email, password: password);
    final tokens = _extractTokens(raw);
    final userMap = _extractUserMap(raw);
    final user = _mapToAuthUser(userMap);

    if (expectedRole != null && user.role != expectedRole) {
      throw const AuthException(
        'El usuario no corresponde al perfil seleccionado. Verifica el acceso elegido.',
        code: 'ROLE_MISMATCH',
      );
    }

    await _tokenStorage.writeTokens(
      accessToken: tokens.accessToken,
      refreshToken: tokens.refreshToken,
    );
    _accessToken = tokens.accessToken;

    var resolvedUser = user;
    if (resolvedUser.name.trim().isEmpty) {
      try {
        final rawMe = await _service.getCurrentUser();
        final meUser = _mapToAuthUser(rawMe);
        if (meUser.id.isNotEmpty) {
          resolvedUser = meUser;
        }
      } catch (_) {
        // Keep the basic user from /auth/login if /auth/me fails or is unavailable.
      }
    }

    _currentUser = resolvedUser;
    return resolvedUser;
  }

  /// Restores the saved session by validating it against `GET /auth/me`.
  /// Clears persisted tokens only on 401/invalid-token errors, preserving
  /// local credentials when offline or timing out.
  Future<AuthUser?> restoreSession() async {
    String? savedAccessToken;
    try {
      savedAccessToken = await _tokenStorage.readAccessToken();
      final savedRefreshToken = await _tokenStorage.readRefreshToken();
      final hasAccessToken =
          savedAccessToken != null && savedAccessToken.trim().isNotEmpty;
      final hasRefreshToken =
          savedRefreshToken != null && savedRefreshToken.trim().isNotEmpty;

      if (!hasAccessToken && !hasRefreshToken) {
        _currentUser = null;
        _accessToken = null;
        return null;
      }

      if (hasAccessToken) {
        final remaining = AuthInterceptor.extractJwtSecondsRemaining(
          savedAccessToken,
        );
        if (remaining != null &&
            remaining <= AuthInterceptor.tokenExpiringThresholdSeconds) {
          notifyTokenExpiring(expiresInSeconds: remaining > 0 ? remaining : 0);
        }
      }

      if (!hasAccessToken && hasRefreshToken) {
        final refreshed = await refreshSession();
        if (refreshed == null || refreshed.trim().isEmpty) {
          return null;
        }
      }

      final rawUser = await _service.getCurrentUser();
      final user = _mapToAuthUser(rawUser);
      final activeAccessToken =
          await _tokenStorage.readAccessToken() ?? savedAccessToken;

      if (activeAccessToken == null || activeAccessToken.trim().isEmpty) {
        throw const AuthException(
          'No active access token found after session validation.',
          code: 'INVALID_TOKEN',
        );
      }

      _currentUser = user;
      _accessToken = activeAccessToken;
      return user;
    } on UnauthorizedException {
      await forceClearSession(emitExpiredEvent: true);
      return null;
    } on AuthException catch (e) {
      if (_isInvalidSessionAuthCode(e.code)) {
        await forceClearSession(emitExpiredEvent: true);
        return null;
      }
      return _currentUser;
    } on NetworkConnectionException {
      if (savedAccessToken != null && savedAccessToken.trim().isNotEmpty) {
        _accessToken ??= savedAccessToken;
      }
      return _currentUser;
    } on TimeoutNetworkException {
      if (savedAccessToken != null && savedAccessToken.trim().isNotEmpty) {
        _accessToken ??= savedAccessToken;
      }
      return _currentUser;
    } on TimeoutException {
      if (savedAccessToken != null && savedAccessToken.trim().isNotEmpty) {
        _accessToken ??= savedAccessToken;
      }
      return _currentUser;
    } catch (_) {
      return _currentUser;
    }
  }

  static bool _isInvalidSessionAuthCode(String? code) {
    return switch (code) {
      'UNAUTHORIZED' ||
      'INVALID_CREDENTIALS' ||
      'INVALID_TOKEN' ||
      'MALFORMED_TOKEN' ||
      'USER_NOT_FOUND' => true,
      _ => false,
    };
  }

  /// Rotates the stored session tokens using the persisted refresh token.
  Future<String?> refreshSession() async {
    final savedRefreshToken = await _tokenStorage.readRefreshToken();
    if (savedRefreshToken == null || savedRefreshToken.trim().isEmpty) {
      await forceClearSession(emitExpiredEvent: true);
      return null;
    }

    notifyTokenExpiring();

    try {
      final raw = await _service.refreshTokens(refreshToken: savedRefreshToken);
      final tokens = _extractTokens(raw);
      final nextRefreshToken = tokens.refreshToken ?? savedRefreshToken;

      await _tokenStorage.writeTokens(
        accessToken: tokens.accessToken,
        refreshToken: nextRefreshToken,
      );
      _accessToken = tokens.accessToken;
      return tokens.accessToken;
    } on UnauthorizedException {
      await forceClearSession(emitExpiredEvent: true);
      rethrow;
    } on AuthException catch (e) {
      if (_isInvalidSessionAuthCode(e.code)) {
        await forceClearSession(emitExpiredEvent: true);
      }
      rethrow;
    }
  }

  /// Clears in-memory and persisted credentials when the session expires.
  Future<void> forceClearSession({bool emitExpiredEvent = false}) async {
    _currentUser = null;
    _accessToken = null;
    try {
      await _tokenStorage.clearTokens();
    } catch (_) {
      // Access stays closed even if secure storage fails to wipe.
    }
    if (emitExpiredEvent) {
      notifySessionExpired();
    }
  }

  /// Registers a patient account without opening an authenticated session.
  Future<AuthUser> register({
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
    final raw = await _service.register(
      email: email,
      password: password,
      dni: dni,
      firstName: firstName,
      lastName: lastName,
      birthDate: birthDate,
      gender: gender,
      phone: phone,
      address: address,
    );

    return _mapToAuthUser(_extractUserMap(raw));
  }

  /// Revokes the active refresh token on the server and clears local tokens.
  Future<void> logout() async {
    final refreshToken = await _tokenStorage.readRefreshToken();
    if (_accessToken != null ||
        (refreshToken != null && refreshToken.isNotEmpty)) {
      try {
        await _service.logout(refreshToken: refreshToken);
      } catch (_) {
        // Local cleanup proceeds even if the remote logout call fails.
      }
    }

    await forceClearSession();
    emitEvent(const LoggedOutEvent());
  }

  ({String accessToken, String? refreshToken}) _extractTokens(
    Map<String, dynamic> raw,
  ) {
    final tokensContainer = raw['tokens'] is Map
        ? Map<String, dynamic>.from(raw['tokens'] as Map)
        : raw;

    final accessToken =
        (tokensContainer['accessToken'] ?? tokensContainer['token'])
            ?.toString();
    if (accessToken == null || accessToken.trim().isEmpty) {
      throw const AuthException(
        'Missing access token in authentication response.',
        code: 'INVALID_TOKEN',
      );
    }

    final refreshToken = tokensContainer['refreshToken']?.toString();
    return (
      accessToken: accessToken,
      refreshToken: refreshToken != null && refreshToken.trim().isNotEmpty
          ? refreshToken
          : null,
    );
  }

  Map<String, dynamic> _extractUserMap(Map<String, dynamic> raw) {
    if (raw['user'] is Map) {
      return Map<String, dynamic>.from(raw['user'] as Map);
    }
    return raw;
  }

  AuthUser _mapToAuthUser(Map<String, dynamic> map) {
    final rawRole = (map['role'] ?? map['rol'] ?? 'patient')
        .toString()
        .trim()
        .toLowerCase();
    final role = switch (rawRole) {
      'practitioner' ||
      'profesional' ||
      'healthstaff' ||
      'doctor' => UserRole.healthStaff,
      'admin' ||
      'administrativo' ||
      'administrative' => UserRole.administrative,
      _ => UserRole.patient,
    };

    final rawProfile = map['profile'] ?? map['perfil'];
    final profile = rawProfile is Map
        ? Map<String, dynamic>.from(rawProfile)
        : null;

    final firstName =
        (profile?['firstName'] ??
                profile?['nombre'] ??
                map['firstName'] ??
                map['nombre'] ??
                '')
            .toString()
            .trim();
    final lastName =
        (profile?['lastName'] ??
                profile?['apellido'] ??
                map['lastName'] ??
                map['apellido'] ??
                '')
            .toString()
            .trim();
    final combinedName = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');
    final resolvedName = combinedName.isNotEmpty
        ? combinedName
        : (map['name'] ?? '').toString();

    final specialties = profile?['specialties'] ?? profile?['especialidades'];
    final primarySpecialty = specialties is List && specialties.isNotEmpty
        ? specialties.first.toString()
        : map['specialty'] as String?;

    return AuthUser(
      id: (map['id'] ?? map['_id'] ?? '').toString(),
      profileId:
          (map['profileId'] ??
                  map['patientId'] ??
                  map['practitionerId'] ??
                  map['perfilId'] ??
                  map['pacienteId'] ??
                  map['profesionalId'] ??
                  profile?['_id'])
              ?.toString(),
      dni: (profile?['dni'] ?? map['dni'] ?? '').toString(),
      name: resolvedName,
      email: (map['email'] ?? '').toString(),
      role: role,
      plan: map['plan'] as String?,
      specialty: primarySpecialty,
      branch: map['branch'] as String?,
      photoUrl: map['photo_url'] as String?,
    );
  }
}
