import 'package:dio/dio.dart';

import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/error_interceptor.dart';
import 'patient_service.dart';

/// Stateless HTTP implementation of [IPatientService] backed by [ApiClient].
class HttpPatientService implements IPatientService {
  const HttpPatientService({required ApiClient apiClient})
    : _apiClient = apiClient;

  final ApiClient _apiClient;

  /// Fetches the authenticated user's linked patient profile from `GET /auth/me`.
  @override
  Future<Map<String, dynamic>> getProfile() async {
    try {
      final response = await _apiClient.dio.get<dynamic>('/auth/me');
      final data = ApiClient.unwrapData(response.data);
      if (data is! Map) {
        throw StateError('Unexpected /auth/me response payload.');
      }

      final userMap = Map<String, dynamic>.from(data);
      final rawProfile = userMap['profile'] ?? userMap['perfil'];
      if (rawProfile is Map) {
        final profileMap = Map<String, dynamic>.from(rawProfile);
        return {
          ...profileMap,
          'email': userMap['email'] ?? profileMap['email'] ?? '',
          'profileId':
              userMap['profileId'] ?? userMap['perfilId'] ?? profileMap['_id'],
        };
      }

      throw StateError(
        'Authenticated user does not have an associated patient profile.',
      );
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  /// Patient self-update is unsupported on the backend (`PUT /patients/:id`
  /// is restricted to administrative staff).
  @override
  Future<Map<String, dynamic>> updateProfile({
    required Map<String, dynamic> profileData,
  }) {
    throw UnsupportedError(
      'Patient profile updates are restricted to administrative users via PUT /patients/:id.',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> getPatients({String? search}) async {
    try {
      final cleanSearch = search?.trim() ?? '';
      final response = await _apiClient.dio.get<dynamic>(
        '/patients',
        queryParameters: {
          'limit': 100,
          if (cleanSearch.isNotEmpty) 'search': cleanSearch,
        },
      );
      final directList = ApiClient.unwrapList(response.data);
      if (directList.isNotEmpty) return directList;

      final unwrapped = ApiClient.unwrapData(response.data);
      if (unwrapped is Map) {
        for (final key in const ['patients', 'pacientes', 'items', 'docs']) {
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

  /// Fetches a patient by [patientId] via `GET /patients/:id`.
  @override
  Future<Map<String, dynamic>> getPatientById({
    required String patientId,
  }) async {
    final cleanId = patientId.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('patientId is required.');
    }
    try {
      final response = await _apiClient.dio.get<dynamic>('/patients/$cleanId');
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw StateError('Unexpected /patients/$cleanId response payload.');
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> createPatient({
    required Map<String, dynamic> patientData,
  }) async {
    final payload = _normalizePatientPayload(patientData, includeDni: true);
    try {
      final response = await _apiClient.dio.post<dynamic>(
        '/patients',
        data: payload,
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw StateError('Unexpected /patients response payload.');
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  @override
  Future<Map<String, dynamic>> updatePatient({
    required String patientId,
    required Map<String, dynamic> patientData,
  }) async {
    final payload = _normalizePatientPayload(patientData, includeDni: false);
    try {
      final response = await _apiClient.dio.put<dynamic>(
        '/patients/$patientId',
        data: payload,
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      throw StateError('Unexpected /patients/$patientId response payload.');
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

  Map<String, dynamic> _normalizePatientPayload(
    Map<String, dynamic> raw, {
    required bool includeDni,
  }) {
    var firstName = (raw['firstName'] ?? raw['nombre'] ?? '').toString().trim();
    var lastName = (raw['lastName'] ?? raw['apellido'] ?? '').toString().trim();
    final fullName = (raw['name'] ?? '').toString().trim();
    if (fullName.isNotEmpty && (firstName.isEmpty || lastName.isEmpty)) {
      final parts = fullName
          .split(RegExp(r'\s+'))
          .where((part) => part.isNotEmpty)
          .toList();
      if (firstName.isEmpty && parts.isNotEmpty) {
        firstName = parts.first;
      }
      if (lastName.isEmpty && parts.length > 1) {
        lastName = parts.sublist(1).join(' ');
      }
    }

    final cleanDni = (raw['dni'] ?? '').toString().replaceAll(
      RegExp(r'[^0-9]'),
      '',
    );
    final birthDate = _normalizeBirthDate(
      (raw['birthDate'] ?? raw['birth_date'] ?? raw['fechaNacimiento'] ?? '')
          .toString(),
    );
    final gender = _normalizeGender(
      (raw['gender'] ?? raw['sex'] ?? raw['sexo'] ?? '').toString(),
    );
    final phone = (raw['phone'] ?? raw['telefono'] ?? '').toString().trim();
    final address = (raw['address'] ?? raw['direccion'] ?? '')
        .toString()
        .trim();

    return <String, dynamic>{
      if (includeDni && cleanDni.isNotEmpty) 'dni': cleanDni,
      if (firstName.isNotEmpty) 'firstName': firstName,
      if (lastName.isNotEmpty) 'lastName': lastName,
      if (birthDate.isNotEmpty) 'birthDate': birthDate,
      if (gender.isNotEmpty) 'gender': gender,
      if (phone.isNotEmpty) 'phone': phone,
      if (address.isNotEmpty) 'address': address,
    };
  }

  String _normalizeBirthDate(String rawDate) {
    final trimmed = rawDate.trim();
    if (trimmed.isEmpty) return '';

    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(trimmed);
    if (isoMatch != null) {
      return '${isoMatch.group(1)}-${isoMatch.group(2)}-${isoMatch.group(3)}';
    }

    final dmyMatch = RegExp(
      r'^(\d{1,2})\s*[/-]\s*(\d{1,2})\s*[/-]\s*(\d{4})$',
    ).firstMatch(trimmed);
    if (dmyMatch != null) {
      final day = dmyMatch.group(1)!.padLeft(2, '0');
      final month = dmyMatch.group(2)!.padLeft(2, '0');
      final year = dmyMatch.group(3)!;
      return '$year-$month-$day';
    }

    return trimmed;
  }

  String _normalizeGender(String rawGender) {
    final normalized = rawGender.trim().toLowerCase();
    if (normalized.isEmpty) return '';
    if (normalized == 'm' ||
        normalized == 'masculino' ||
        normalized == 'male') {
      return 'M';
    }
    if (normalized == 'f' ||
        normalized == 'femenino' ||
        normalized == 'female') {
      return 'F';
    }
    return 'OTHER';
  }
}
