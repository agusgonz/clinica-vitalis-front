import 'package:dio/dio.dart';

import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/error_interceptor.dart';
import 'notification_service.dart';

/// Stateless HTTP implementation of [INotificationService] aligned with Swagger
/// FCM token endpoints (`/notifications/fcm-token`).
///
/// Since Swagger does not expose a remote notifications feed or read-receipt endpoint,
/// the notification inbox and `isRead` state are backed locally by SQLite
/// (`notifications_inbox`) via `NotificationRepository` and `NotificationsDao`.
class HttpNotificationService implements INotificationService {
  const HttpNotificationService({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  static const String fcmTokenEndpoint = '/notifications/fcm-token';

  /// Swagger does not expose a remote notifications feed endpoint;
  /// `NotificationRepository` reads the local SQLite `notifications_inbox` directly.
  @override
  Future<List<Map<String, dynamic>>> getNotifications() async {
    return const [];
  }

  /// No-op HTTP implementation: `isRead` is persisted locally in SQLite without fictitious endpoints.
  @override
  Future<Map<String, dynamic>> markAsRead(String id) async {
    return {'id': id, 'is_read': true};
  }

  /// Registers an FCM device token via `POST /notifications/fcm-token`.
  @override
  Future<Map<String, dynamic>> registerDeviceToken(
    String token, {
    String? device,
  }) async {
    final normalizedDevice = switch (device?.trim().toLowerCase()) {
      'android' => 'android',
      'ios' => 'ios',
      'web' => 'web',
      _ => 'unknown',
    };
    try {
      final response = await _apiClient.dio.post<dynamic>(
        fcmTokenEndpoint,
        data: {'token': token.trim(), 'device': normalizedDevice},
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'success': true};
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  /// Unregisters an FCM device token via `DELETE /notifications/fcm-token`.
  @override
  Future<Map<String, dynamic>> unregisterDeviceToken({String? token}) async {
    final cleanToken = token?.trim();
    try {
      final response = await _apiClient.dio.delete<dynamic>(
        fcmTokenEndpoint,
        data: (cleanToken != null && cleanToken.isNotEmpty)
            ? {'token': cleanToken}
            : null,
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'success': true};
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  Never _rethrowApiException(DioException e) {
    final normalized = e.error is ApiException
        ? e.error! as ApiException
        : ErrorInterceptor.normalizeDioError(e);
    throw normalized;
  }
}
