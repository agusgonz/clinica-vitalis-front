import 'package:dio/dio.dart';

import '../../domain/models/medical_problem.dart';
import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/error_interceptor.dart';
import 'medical_problem_service.dart';

/// Stateless HTTP implementation of [IMedicalProblemService] backed by [ApiClient].
class HttpMedicalProblemService implements IMedicalProblemService {
  const HttpMedicalProblemService({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// Fetches medical problems for [patientId] via `GET /patients/:id/medical-problems`,
  /// supporting optional [category] (`acute` | `chronic` | `history`) and [isActive] filters,
  /// or falls back to the authenticated patient's `GET /patients/me/medical-history`.
  @override
  Future<List<Map<String, dynamic>>> getProblems({
    String? patientId,
    String? category,
    bool? isActive,
  }) async {
    final cleanPatientId = patientId?.trim() ?? '';
    try {
      if (cleanPatientId.isNotEmpty) {
        final queryParams = <String, dynamic>{
          if (category != null && category.trim().isNotEmpty)
            'category': MedicalProblemCategory.fromApi(category).apiValue,
          'isActive': ?isActive,
        };
        final response = await _apiClient.dio.get<dynamic>(
          '/patients/$cleanPatientId/medical-problems',
          queryParameters: queryParams.isEmpty ? null : queryParams,
        );
        final directList = ApiClient.unwrapList(response.data);
        if (directList.isNotEmpty) return directList;

        final unwrapped = ApiClient.unwrapData(response.data);
        if (unwrapped is Map) {
          for (final key in const [
            'medicalProblems',
            'problemasMedicos',
            'items',
            'docs',
          ]) {
            final nested = unwrapped[key];
            if (nested is List) {
              return nested
                  .whereType<Map>()
                  .map((item) => Map<String, dynamic>.from(item))
                  .toList();
            }
          }
        }
        return const [];
      }

      final response = await _apiClient.dio.get<dynamic>(
        '/patients/me/medical-history',
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is! Map) {
        throw StateError(
          'Unexpected /patients/me/medical-history response payload.',
        );
      }

      final rawProblems = data['medicalProblems'] ?? data['problemasMedicos'];
      if (rawProblems is! List) {
        return const [];
      }

      return rawProblems
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  /// Creates a categorized diagnosis via `POST /patients/:id/medical-problems`.
  @override
  Future<Map<String, dynamic>> createProblem({
    required Map<String, dynamic> problemData,
  }) async {
    final patientId =
        (problemData['patientId'] ?? problemData['patient_id'] ?? '')
            .toString()
            .trim();
    if (patientId.isEmpty) {
      throw ArgumentError('patientId is required to create a medical problem.');
    }

    final encounterId =
        (problemData['encounterId'] ?? problemData['encounter_id'] ?? '')
            .toString()
            .trim();
    final practitionerId =
        (problemData['practitionerId'] ?? problemData['practitioner_id'] ?? '')
            .toString()
            .trim();

    final payload = <String, dynamic>{
      'title': (problemData['title'] ?? '').toString().trim(),
      'category': MedicalProblemCategory.fromApi(
        problemData['category']?.toString(),
      ).apiValue,
      if (encounterId.isNotEmpty) 'encounterId': encounterId,
      if (practitionerId.isNotEmpty) 'practitionerId': practitionerId,
      if (problemData['diagnosisDate'] != null)
        'diagnosisDate': problemData['diagnosisDate'],
      if (problemData['isActive'] != null) 'isActive': problemData['isActive'],
    };

    try {
      final response = await _apiClient.dio.post<dynamic>(
        '/patients/$patientId/medical-problems',
        data: payload,
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return payload;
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
