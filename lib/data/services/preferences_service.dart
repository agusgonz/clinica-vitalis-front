import 'package:shared_preferences/shared_preferences.dart';

/// Application preferences service backed exclusively by [SharedPreferencesAsync].
///
/// Centralizes key definitions, fallback defaults, and allow-listed clearing
/// to avoid accidental deletion of third-party SDK keys on the device.
class PreferencesService {
  /// Creates a [PreferencesService] wrapping [prefs] (or a lazy
  /// [SharedPreferencesAsync] instance when omitted).
  PreferencesService({SharedPreferencesAsync? prefs}) : _prefs = prefs;

  /// Storage key for the last authenticated user email.
  static const String keyLastLoginEmail = 'last_login_email';

  /// Storage key tracking whether the user completed onboarding.
  static const String keyOnboardingSeen = 'onboarding_seen';

  /// Storage key for the selected UI theme mode (`system`, `light`, `dark`).
  static const String keyPreferredThemeMode = 'preferred_theme_mode';

  /// Storage key for the appointments cache last sync timestamp (epoch ms).
  static const String keyLastSyncAppointments = 'last_sync_appointments';

  /// Storage key for the medical history cache last sync timestamp (epoch ms).
  static const String keyLastSyncHistory = 'last_sync_history';

  /// Complete allow-list of Vitalis keys managed by this service.
  static const Set<String> allKeys = {
    keyLastLoginEmail,
    keyOnboardingSeen,
    keyPreferredThemeMode,
    keyLastSyncAppointments,
    keyLastSyncHistory,
  };

  /// Default email value when none is persisted.
  static const String defaultLastLoginEmail = '';

  /// Default onboarding completion flag when none is persisted.
  static const bool defaultOnboardingSeen = false;

  /// Default theme mode identifier when none is persisted.
  static const String defaultPreferredThemeMode = 'system';

  /// Default epoch millisecond sentinel indicating never synced.
  static const int defaultLastSyncMs = 0;

  SharedPreferencesAsync? _prefs;

  SharedPreferencesAsync get _effectivePrefs =>
      _prefs ??= SharedPreferencesAsync();

  /// Returns the persisted login email, defaulting to [defaultLastLoginEmail].
  Future<String> getLastLoginEmail() async {
    return (await _effectivePrefs.getString(keyLastLoginEmail)) ??
        defaultLastLoginEmail;
  }

  /// Persists the last login [email].
  Future<void> setLastLoginEmail(String email) {
    return _effectivePrefs.setString(keyLastLoginEmail, email);
  }

  /// Returns whether onboarding has been seen, defaulting to [defaultOnboardingSeen].
  Future<bool> getOnboardingSeen() async {
    return (await _effectivePrefs.getBool(keyOnboardingSeen)) ??
        defaultOnboardingSeen;
  }

  /// Persists the [seen] onboarding state.
  Future<void> setOnboardingSeen(bool seen) {
    return _effectivePrefs.setBool(keyOnboardingSeen, seen);
  }

  /// Returns the preferred theme mode, defaulting to [defaultPreferredThemeMode].
  Future<String> getPreferredThemeMode() async {
    return (await _effectivePrefs.getString(keyPreferredThemeMode)) ??
        defaultPreferredThemeMode;
  }

  /// Persists the preferred theme [mode].
  Future<void> setPreferredThemeMode(String mode) {
    return _effectivePrefs.setString(keyPreferredThemeMode, mode);
  }

  /// Returns the appointments last sync epoch milliseconds, defaulting to [defaultLastSyncMs].
  Future<int> getLastSyncAppointmentsMs() async {
    return (await _effectivePrefs.getInt(keyLastSyncAppointments)) ??
        defaultLastSyncMs;
  }

  /// Returns the appointments last sync [DateTime], or `null` if never synced.
  Future<DateTime?> getLastSyncAppointments() async {
    final ms = await getLastSyncAppointmentsMs();
    return ms <= defaultLastSyncMs
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Persists the appointments last sync [timestamp].
  Future<void> setLastSyncAppointments(DateTime timestamp) {
    return _effectivePrefs.setInt(
      keyLastSyncAppointments,
      timestamp.millisecondsSinceEpoch,
    );
  }

  /// Returns the medical history last sync epoch milliseconds, defaulting to [defaultLastSyncMs].
  Future<int> getLastSyncHistoryMs() async {
    return (await _effectivePrefs.getInt(keyLastSyncHistory)) ??
        defaultLastSyncMs;
  }

  /// Returns the medical history last sync [DateTime], or `null` if never synced.
  Future<DateTime?> getLastSyncHistory() async {
    final ms = await getLastSyncHistoryMs();
    return ms <= defaultLastSyncMs
        ? null
        : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  /// Persists the medical history last sync [timestamp].
  Future<void> setLastSyncHistory(DateTime timestamp) {
    return _effectivePrefs.setInt(
      keyLastSyncHistory,
      timestamp.millisecondsSinceEpoch,
    );
  }

  /// Clears only the keys owned by Vitalis via [allowList] to preserve external SDK keys.
  Future<void> clear() {
    return _effectivePrefs.clear(allowList: allKeys);
  }
}
