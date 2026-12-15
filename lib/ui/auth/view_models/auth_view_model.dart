import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../core/platform/app_policies.dart';
import '../../../core/services/clinical_event_bus.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../domain/events/auth_events.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/auth_user.dart';
import '../../core/enums/loading_status.dart';

/// ViewModel managing authentication state, login/register commands, and session lifecycle.
class AuthViewModel extends ChangeNotifier {
  AuthViewModel({
    required AuthRepository authRepository,
    NotificationRepository? notificationRepository,
    AppCapabilities? capabilities,
    AppPolicies policies = const AppPolicies(),
    FutureOr<void> Function()? purgeLocalCache,
    ClinicalEventBus? eventBus,
  }) : _authRepository = authRepository,
       _notificationRepository = notificationRepository,
       _capabilities = capabilities ?? AppCapabilities(),
       _policies = policies,
       _purgeLocalCache = purgeLocalCache {
    _sessionExpiredSub = eventBus?.on<SessionExpired>().listen((_) {
      if (isAuthenticated) {
        handleSessionExpired();
      }
    });
    _authEventsSubscription = _authRepository.events.listen(_handleAuthEvent);
  }

  final AuthRepository _authRepository;
  final NotificationRepository? _notificationRepository;
  final AppCapabilities _capabilities;
  final AppPolicies _policies;
  final FutureOr<void> Function()? _purgeLocalCache;
  StreamSubscription<SessionExpired>? _sessionExpiredSub;
  StreamSubscription<AuthEvent>? _authEventsSubscription;

  void _handleAuthEvent(AuthEvent event) {
    if (event is SessionExpiredEvent) {
      _errorMessage = event.message;
      notifyListeners();
    }
  }

  LoadingStatus _status = LoadingStatus.success;
  LoadingStatus get status => _status;

  /// Indicates whether an authentication operation is currently in progress.
  bool get isLoading => _status == LoadingStatus.loading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  bool _isRestoringSession = false;
  bool get isRestoringSession => _isRestoringSession;
  bool _isHandlingSessionExpired = false;

  /// Validates and restores a persisted session before showing login.
  Future<void> restoreSession() async {
    if (_isRestoringSession) return;
    _isRestoringSession = true;
    notifyListeners();
    try {
      await _authRepository.restoreSession();
    } catch (_) {
      // Keep access closed when stored credentials cannot be validated.
    } finally {
      _isRestoringSession = false;
      notifyListeners();
    }
  }

  /// Whether the user currently holds a validated session.
  bool get isAuthenticated => _authRepository.isAuthenticated;

  /// Currently authenticated user, if any.
  AuthUser? get currentUser => _authRepository.currentUser;

  /// Signs in using [email] and [password]. Returns `true` on success.
  Future<bool> login({
    required String email,
    required String password,
    UserRole? expectedRole,
  }) async {
    if (_status == LoadingStatus.loading) return false;
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepository.login(
        email: email,
        password: password,
        expectedRole: expectedRole,
      );
      await _notificationRepository?.registerDeviceToken(
        device: _capabilities.pushDevicePlatform,
      );
      _status = LoadingStatus.success;
      _errorMessage = null;
      return true;
    } on TimeoutException {
      _status = LoadingStatus.error;
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      return false;
    } on TimeoutNetworkException catch (e) {
      _status = LoadingStatus.error;
      _errorMessage = e.message;
      return false;
    } on AuthException catch (e) {
      _status = LoadingStatus.error;
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _status = LoadingStatus.error;
      _errorMessage =
          'Ocurrió un error inesperado al iniciar sesión. Intente nuevamente.';
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Registers a new patient account without starting a session.
  Future<bool> register({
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
    if (_status == LoadingStatus.loading) return false;
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      await _authRepository.register(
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
      if (isAuthenticated) {
        await _notificationRepository?.registerDeviceToken(
          device: _capabilities.pushDevicePlatform,
        );
      }
      _status = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _status = LoadingStatus.error;
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      return false;
    } on TimeoutNetworkException catch (e) {
      _status = LoadingStatus.error;
      _errorMessage = e.message;
      return false;
    } on AuthException catch (e) {
      _status = LoadingStatus.error;
      _errorMessage = e.message;
      return false;
    } catch (_) {
      _status = LoadingStatus.error;
      _errorMessage =
          'Ocurrió un error inesperado al registrarte. Intenta nuevamente.';
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Signs out and clears local session tokens.
  Future<void> logout() async {
    _status = LoadingStatus.loading;
    notifyListeners();

    try {
      await _notificationRepository?.unregisterDeviceToken();
    } catch (_) {}

    try {
      await _authRepository.logout();
    } finally {
      try {
        if (_policies.shouldPurgeCacheOnLogout) {
          await _purgeLocalCache?.call();
        }
      } finally {
        _status = LoadingStatus.success;
        _errorMessage = null;
        notifyListeners();
      }
    }
  }

  /// Clears in-memory session when the HTTP layer signals an unrecoverable 401.
  Future<void> handleSessionExpired() async {
    if (_isHandlingSessionExpired) return;
    _isHandlingSessionExpired = true;
    try {
      await _authRepository.forceClearSession();
      if (_policies.shouldPurgeCacheOnLogout) {
        await _purgeLocalCache?.call();
      }
      _status = LoadingStatus.success;
      _errorMessage = 'Tu sesión expiró. Inicia sesión nuevamente.';
      notifyListeners();
    } finally {
      _isHandlingSessionExpired = false;
    }
  }

  /// Clears any visible authentication error message.
  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _sessionExpiredSub?.cancel();
    _authEventsSubscription?.cancel();
    _authEventsSubscription = null;
    super.dispose();
  }
}
