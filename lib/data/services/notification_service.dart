import 'package:dio/dio.dart';

import '../network/api_client.dart';

/// Service contract for fetching and updating patient notifications.
abstract interface class INotificationService {
  /// Returns raw notification payloads for the current user.
  Future<List<Map<String, dynamic>>> getNotifications();

  /// Marks a notification as read.
  Future<Map<String, dynamic>> markAsRead(String id);

  /// Registers an FCM device token.
  Future<Map<String, dynamic>> registerDeviceToken(
    String token, {
    String? device,
  });

  /// Unregisters an FCM device token.
  Future<Map<String, dynamic>> unregisterDeviceToken({String? token});
}

/// Service for querying and updating notifications on the Clínica Vitalis REST API.
///
/// Consumes endpoints:
/// - `GET /api/v1/notificaciones`
/// - `PUT /api/v1/notificaciones/:id/leida`
class NotificationService implements INotificationService {
  /// Creates a [NotificationService] instance.
  ///
  /// If no [dio] or [apiClient] is provided, uses the default configuration
  /// provided by [ApiClient].
  NotificationService({Dio? dio, ApiClient? apiClient})
    : _dio = dio ?? (apiClient?.dio ?? ApiClient().dio);

  final Dio _dio;

  /// Base path for the notifications resource on the REST API.
  static const String endpoint = '/api/v1/notificaciones';

  /// Path for registering device tokens on the REST API.
  static const String deviceTokenEndpoint = '/api/v1/dispositivos/token';

  /// Sample notifications compliant with Privacy Laws No. 25.326 and 26.529.
  static const List<Map<String, dynamic>> defaultNotifications = [
    {
      'id': 'notif_1',
      'title': 'Turno Recordatorio',
      'message': 'Dr. Roberto Gómez (Cardiología) hoy 10:30 hs.',
      'date': 'Hace 10 minutos',
      'is_read': false,
      'type': 'appointmentReminder',
    },
    {
      'id': 'notif_2',
      'title': 'Resultado Disponible',
      'message': 'Análisis Clínico de Sangre subido por Laboratorio Central.',
      'date': 'Ayer',
      'is_read': true,
      'type': 'resultAvailable',
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> getNotifications() async {
    final response = await _dio.get<dynamic>(endpoint);
    final data = response.data;

    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } else if (data is Map) {
      final list = data['data'] ?? data['notificaciones'] ?? data['items'];
      if (list is List) {
        return list
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    }

    return [];
  }

  @override
  Future<Map<String, dynamic>> markAsRead(String id) async {
    final response = await _dio.put<dynamic>('$endpoint/$id/leida');
    final data = response.data;

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return {'id': id, 'is_read': true};
  }

  @override
  Future<Map<String, dynamic>> registerDeviceToken(
    String token, {
    String? device,
  }) async {
    final payload = <String, dynamic>{'token': token};
    if (device != null) {
      payload['device'] = device;
    }

    final response = await _dio.post<dynamic>(
      deviceTokenEndpoint,
      data: payload,
    );
    final data = response.data;

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> unregisterDeviceToken({String? token}) async {
    final payload = token != null ? <String, dynamic>{'token': token} : null;
    final response = await _dio.delete<dynamic>(
      deviceTokenEndpoint,
      data: payload,
    );
    final data = response.data;

    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }

    return {'success': true};
  }
}

/// Stateless empty implementation of [INotificationService] used when connected
/// to the real backend until a dedicated notifications endpoint is exposed.
class EmptyNotificationService implements INotificationService {
  const EmptyNotificationService();

  @override
  Future<List<Map<String, dynamic>>> getNotifications() async {
    return const [];
  }

  @override
  Future<Map<String, dynamic>> markAsRead(String id) async {
    return {'id': id, 'is_read': true};
  }

  @override
  Future<Map<String, dynamic>> registerDeviceToken(
    String token, {
    String? device,
  }) async {
    return {'success': true};
  }

  @override
  Future<Map<String, dynamic>> unregisterDeviceToken({String? token}) async {
    return {'success': true};
  }
}
