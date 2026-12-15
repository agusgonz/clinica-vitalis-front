import 'package:dio/dio.dart';

/// Centralized HTTP client using Dio for Clínica Vitalis REST API.
class ApiClient {
  ApiClient({String? baseUrl, Dio? customDio, List<Interceptor>? interceptors})
    : dio = customDio ?? Dio() {
    dio.options = BaseOptions(
      baseUrl: baseUrl ?? defaultBaseUrl,
      connectTimeout: defaultTimeout,
      receiveTimeout: defaultTimeout,
      sendTimeout: defaultTimeout,
      headers: Map<String, dynamic>.from(defaultHeaders),
    );

    if (interceptors != null && interceptors.isNotEmpty) {
      dio.interceptors.addAll(interceptors);
    }
  }

  static const String defaultBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3000/api/v1',
  );

  static const Duration defaultTimeout = Duration(seconds: 10);

  static const Map<String, dynamic> defaultHeaders = {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
  };

  final Dio dio;

  void addInterceptor(Interceptor interceptor) {
    dio.interceptors.add(interceptor);
  }

  /// Extracts the `data` payload from the backend `ApiResponse` envelope.
  ///
  /// Falls back to returning [responseData] directly when no envelope is present.
  static dynamic unwrapData(dynamic responseData) {
    if (responseData is Map<String, dynamic> &&
        responseData.containsKey('data')) {
      return responseData['data'];
    }
    if (responseData is Map && responseData.containsKey('data')) {
      return responseData['data'];
    }
    return responseData;
  }

  /// Extracts a list payload from the backend `ApiResponse` envelope.
  static List<Map<String, dynamic>> unwrapList(dynamic responseData) {
    final unwrapped = unwrapData(responseData);
    if (unwrapped is List) {
      return unwrapped
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return const [];
  }
}
