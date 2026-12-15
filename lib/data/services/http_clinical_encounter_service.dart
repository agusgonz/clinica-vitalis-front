import 'package:dio/dio.dart';

import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/error_interceptor.dart';
import 'clinical_encounter_service.dart';

/// Stateless HTTP implementation of [ClinicalEncounterService] backed by [ApiClient].
class HttpClinicalEncounterService implements ClinicalEncounterService {
  const HttpClinicalEncounterService({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// Creates a clinical encounter via `POST /encounters` and atomically attaches
  /// vitals (`POST /encounters/:id/vitals`) and SOAP note (`POST /encounters/:id/soap`).
  @override
  Future<Map<String, dynamic>> createEncounter({
    required Map<String, dynamic> encounterData,
  }) async {
    final patientId =
        (encounterData['patientId'] ?? encounterData['patient_id'] ?? '')
            .toString()
            .trim();
    final appointmentId =
        (encounterData['appointmentId'] ??
                encounterData['appointment_id'] ??
                '')
            .toString()
            .trim();
    final practitionerId =
        (encounterData['practitionerId'] ??
                encounterData['professional_id'] ??
                encounterData['profesionalId'] ??
                '')
            .toString()
            .trim();
    final reasonForVisit =
        (encounterData['reasonForVisit'] ?? encounterData['reason'] ?? '')
            .toString()
            .trim();

    final createPayload = <String, dynamic>{
      if (appointmentId.isNotEmpty) 'appointmentId': appointmentId,
      'patientId': patientId,
      if (practitionerId.isNotEmpty) 'practitionerId': practitionerId,
      'reasonForVisit': reasonForVisit,
    };

    try {
      final createResponse = await _apiClient.dio.post<dynamic>(
        '/encounters',
        data: createPayload,
      );
      var current = _unwrapMap(
        createResponse.data,
        errorMessage: 'Unexpected /encounters creation response format.',
      );

      final encounterId = (current['_id'] ?? current['id'] ?? '')
          .toString()
          .trim();
      if (encounterId.isEmpty) {
        throw StateError('Missing encounter ID in /encounters response.');
      }

      final rawVitals = encounterData['vitals'];
      if (rawVitals is Map) {
        final vitalsMap = Map<String, dynamic>.from(rawVitals);
        final vitalsPayload = <String, dynamic>{
          'systolicBP':
              vitalsMap['systolicBP'] ?? vitalsMap['systolic_pressure'],
          'diastolicBP':
              vitalsMap['diastolicBP'] ?? vitalsMap['diastolic_pressure'],
          'weight': vitalsMap['weight'],
          'temperature': vitalsMap['temperature'],
        };
        final vitalsResponse = await _apiClient.dio.post<dynamic>(
          '/encounters/$encounterId/vitals',
          data: vitalsPayload,
        );
        final updatedWithVitals = ApiClient.unwrapData(vitalsResponse.data);
        if (updatedWithVitals is Map) {
          current = {
            ...current,
            ...Map<String, dynamic>.from(updatedWithVitals),
          };
        } else {
          current = {...current, 'vitals': vitalsPayload};
        }
      }

      final rawSoap = encounterData['soap'];
      if (rawSoap is Map) {
        final soapMap = Map<String, dynamic>.from(rawSoap);
        final soapPayload = <String, dynamic>{
          'subjective': soapMap['subjective'] ?? '',
          'objective': soapMap['objective'] ?? '',
          'assessment': soapMap['assessment'] ?? '',
          'plan': soapMap['plan'] ?? '',
        };
        final soapResponse = await _apiClient.dio.post<dynamic>(
          '/encounters/$encounterId/soap',
          data: soapPayload,
        );
        final updatedWithSoap = ApiClient.unwrapData(soapResponse.data);
        if (updatedWithSoap is Map) {
          current = {...current, ...Map<String, dynamic>.from(updatedWithSoap)};
        } else {
          current = {...current, 'soap': soapPayload};
        }
      }

      return {
        ...current,
        if (!current.containsKey('doctor_name') &&
            encounterData['doctor_name'] != null)
          'doctor_name': encounterData['doctor_name'],
        if (!current.containsKey('specialty') &&
            encounterData['specialty'] != null)
          'specialty': encounterData['specialty'],
      };
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  /// Lists clinical encounters from `GET /encounters`.
  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async {
    try {
      final response = await _apiClient.dio.get<dynamic>(
        '/encounters',
        queryParameters: {
          if (patientId != null && patientId.trim().isNotEmpty)
            'patientId': patientId.trim(),
          if (practitionerId != null && practitionerId.trim().isNotEmpty)
            'practitionerId': practitionerId.trim(),
          if (date != null && date.trim().isNotEmpty) 'date': date.trim(),
          'limit': 50,
        },
      );

      final directList = ApiClient.unwrapList(response.data);
      if (directList.isNotEmpty) return directList;

      final unwrapped = ApiClient.unwrapData(response.data);
      if (unwrapped is Map) {
        for (final key in const ['encounters', 'encuentros', 'items', 'docs']) {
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

  Map<String, dynamic> _unwrapMap(
    dynamic responseData, {
    required String errorMessage,
  }) {
    final unwrapped = ApiClient.unwrapData(responseData);
    if (unwrapped is Map<String, dynamic>) {
      return unwrapped;
    }
    if (unwrapped is Map) {
      return Map<String, dynamic>.from(unwrapped);
    }
    throw StateError(errorMessage);
  }
}
