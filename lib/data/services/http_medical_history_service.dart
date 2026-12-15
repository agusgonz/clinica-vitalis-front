import 'package:dio/dio.dart';

import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/error_interceptor.dart';
import 'medical_history_service.dart';

/// Stateless HTTP implementation of [IMedicalHistoryService] backed by [ApiClient].
class HttpMedicalHistoryService implements IMedicalHistoryService {
  const HttpMedicalHistoryService({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// Fetches the authenticated patient's encounters and prescriptions from
  /// `GET /patients/me/medical-history`.
  @override
  Future<List<Map<String, dynamic>>> getRecords() async {
    final history = await _fetchClinicalHistory();
    final records = <Map<String, dynamic>>[];

    final rawEncounters = history['encounters'] ?? history['encuentros'];
    if (rawEncounters is List) {
      for (final item in rawEncounters) {
        if (item is Map) {
          records.add({
            ...Map<String, dynamic>.from(item),
            'record_type': 'encounter',
          });
        }
      }
    }

    final rawPrescriptions = history['prescriptions'] ?? history['recetas'];
    if (rawPrescriptions is List) {
      for (final item in rawPrescriptions) {
        if (item is Map) {
          records.add({
            ...Map<String, dynamic>.from(item),
            'record_type': 'prescription',
          });
        }
      }
    }

    return records;
  }

  /// Fetches the full patient medical history from
  /// `GET /patients/me/medical-history`.
  @override
  Future<Map<String, dynamic>> getMedicalHistory() => _fetchClinicalHistory();

  /// Fetches the most recent clinical encounter from
  /// `GET /patients/me/medical-history`.
  @override
  Future<Map<String, dynamic>?> getLatestEncounter() async {
    final history = await _fetchClinicalHistory();
    final rawEncounters = history['encounters'] ?? history['encuentros'];
    if (rawEncounters is! List || rawEncounters.isEmpty) {
      return null;
    }

    final encounters = rawEncounters
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

    if (encounters.isEmpty) {
      return null;
    }

    encounters.sort((a, b) {
      final dateA = _parseEncounterDate(a);
      final dateB = _parseEncounterDate(b);
      return dateB.compareTo(dateA);
    });

    return encounters.first;
  }

  Future<Map<String, dynamic>> _fetchClinicalHistory() async {
    try {
      final response = await _apiClient.dio.get<dynamic>(
        '/patients/me/medical-history',
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw StateError(
        'Unexpected /patients/me/medical-history response payload.',
      );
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

  DateTime _parseEncounterDate(Map<String, dynamic> encounter) {
    final rawDate =
        (encounter['date'] ??
                encounter['fecha'] ??
                encounter['createdAt'] ??
                '')
            .toString();
    return DateTime.tryParse(rawDate) ?? DateTime.fromMillisecondsSinceEpoch(0);
  }
}
