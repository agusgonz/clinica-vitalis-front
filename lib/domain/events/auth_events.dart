/// Event hierarchy for authentication and session lifecycle.
sealed class AuthEvent {
  const AuthEvent();
}

/// Emitted when the JWT token is about to expire.
class TokenExpiringEvent extends AuthEvent {
  const TokenExpiringEvent({this.expiresInSeconds});
  final int? expiresInSeconds;
}

/// Emitted when the user has explicitly signed out.
class LoggedOutEvent extends AuthEvent {
  const LoggedOutEvent({this.reason = 'user_logout'});
  final String reason;
}

/// Emitted when the token has expired or the server responded with 401/403.
class SessionExpiredEvent extends AuthEvent {
  const SessionExpiredEvent({
    this.message = 'Tu sesión ha expirado. Por favor, ingresa nuevamente.',
  });
  final String message;
}
