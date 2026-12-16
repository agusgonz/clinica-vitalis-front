import 'package:dio/dio.dart';

import '../network/api_client.dart';
import '../network/exceptions/api_exception.dart';
import '../network/interceptors/error_interceptor.dart';
import 'appointment_service.dart';

/// Stateless HTTP implementation of [AppointmentService] backed by [ApiClient].
class HttpAppointmentService implements AppointmentService {
  const HttpAppointmentService({
    required ApiClient apiClient,
    bool Function()? preferGlobalAppointments,
    bool Function()? preferPractitionerAppointments,
  }) : _apiClient = apiClient,
       _preferGlobalAppointments = preferGlobalAppointments,
       _preferPractitionerAppointments = preferPractitionerAppointments;

  final ApiClient _apiClient;
  final bool Function()? _preferGlobalAppointments;
  final bool Function()? _preferPractitionerAppointments;

  /// Derives sorted unique specialties from active practitioners (`GET /practitioners`).
  @override
  Future<List<String>> getSpecialties() async {
    final doctors = await getAvailableDoctors();
    final unique = <String>{};
    for (final doc in doctors) {
      final rawList = doc['specialties'] ?? doc['especialidades'];
      if (rawList is List) {
        for (final item in rawList) {
          final value = item.toString().trim();
          if (value.isNotEmpty) unique.add(value);
        }
      }
      final single = (doc['specialty'] ?? doc['especialidad'] ?? '')
          .toString()
          .trim();
      if (single.isNotEmpty) unique.add(single);
    }
    final sorted = unique.toList()..sort();
    return sorted;
  }

  /// Fetches active healthcare professionals from `GET /practitioners`.
  @override
  Future<List<Map<String, dynamic>>> getAvailableDoctors() async {
    final response = await _apiClient.dio.get<dynamic>(
      '/practitioners',
      queryParameters: const {'isActive': true, 'limit': 100},
    );
    final rawList = _unwrapMapList(
      response.data,
      fallbackKeys: const [
        'practitioners',
        'profesionales',
        'usuarios',
        'items',
        'docs',
      ],
    );
    return rawList
        .map((item) => _normalizePractitionerPayload(item) ?? item)
        .toList();
  }

  /// Fetches a single practitioner via `GET /practitioners/:id`.
  @override
  Future<Map<String, dynamic>> getPractitionerById({
    required String practitionerId,
  }) async {
    final cleanId = practitionerId.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('practitionerId is required.');
    }
    final response = await _apiClient.dio.get<dynamic>(
      '/practitioners/$cleanId',
    );
    final data = ApiClient.unwrapData(response.data);
    final normalized = _normalizePractitionerPayload(data);
    if (normalized != null) {
      return normalized;
    }
    throw StateError('Unexpected /practitioners/$cleanId response payload.');
  }

  /// Creates a healthcare practitioner via `POST /practitioners`.
  @override
  Future<Map<String, dynamic>> createPractitioner({
    required Map<String, dynamic> practitionerData,
  }) async {
    final specialtiesRaw = practitionerData['specialties'];
    final specialties = specialtiesRaw is List
        ? specialtiesRaw
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : <String>[];

    final payload = <String, dynamic>{
      'email': (practitionerData['email'] ?? '')
          .toString()
          .trim()
          .toLowerCase(),
      'password': (practitionerData['password'] ?? '').toString(),
      'licenseNumber':
          (practitionerData['licenseNumber'] ??
                  practitionerData['matricula'] ??
                  '')
              .toString()
              .trim(),
      'firstName': (practitionerData['firstName'] ?? '').toString().trim(),
      'lastName': (practitionerData['lastName'] ?? '').toString().trim(),
      'specialties': specialties,
      if (practitionerData['isActive'] != null)
        'isActive': practitionerData['isActive'],
    };

    final response = await _apiClient.dio.post<dynamic>(
      '/practitioners',
      data: payload,
    );
    final data = ApiClient.unwrapData(response.data);
    final normalized = _normalizePractitionerPayload(
      data,
      fallbackInput: payload,
    );
    if (normalized != null) {
      return normalized;
    }
    throw StateError('Unexpected /practitioners creation response payload.');
  }

  /// Updates an existing healthcare practitioner via `PUT /practitioners/:id`.
  @override
  Future<Map<String, dynamic>> updatePractitioner({
    required String practitionerId,
    required Map<String, dynamic> practitionerData,
  }) async {
    final cleanId = practitionerId.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('practitionerId is required.');
    }

    final payload = <String, dynamic>{};
    if (practitionerData['email'] != null) {
      payload['email'] = practitionerData['email']
          .toString()
          .trim()
          .toLowerCase();
    }
    if (practitionerData['licenseNumber'] != null ||
        practitionerData['matricula'] != null) {
      payload['licenseNumber'] =
          (practitionerData['licenseNumber'] ?? practitionerData['matricula'])
              .toString()
              .trim();
    }
    if (practitionerData['firstName'] != null) {
      payload['firstName'] = practitionerData['firstName'].toString().trim();
    }
    if (practitionerData['lastName'] != null) {
      payload['lastName'] = practitionerData['lastName'].toString().trim();
    }
    if (practitionerData['specialties'] is List) {
      payload['specialties'] = (practitionerData['specialties'] as List)
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (practitionerData['isActive'] != null) {
      payload['isActive'] = practitionerData['isActive'];
    }

    final response = await _apiClient.dio.put<dynamic>(
      '/practitioners/$cleanId',
      data: payload,
    );
    final data = ApiClient.unwrapData(response.data);
    final normalized = _normalizePractitionerPayload(
      data,
      fallbackInput: payload,
    );
    if (normalized != null) {
      return normalized;
    }
    throw StateError('Unexpected /practitioners/$cleanId update payload.');
  }

  /// Fetches weekly availability rules for a practitioner via
  /// `GET /practitioners/:id/availability`.
  @override
  Future<List<Map<String, dynamic>>> getPractitionerAvailability({
    required String practitionerId,
  }) async {
    final cleanId = practitionerId.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('practitionerId is required.');
    }
    final response = await _apiClient.dio.get<dynamic>(
      '/practitioners/$cleanId/availability',
    );
    return _unwrapMapList(
      response.data,
      fallbackKeys: const ['availability', 'schedules', 'items', 'docs'],
    );
  }

  /// Fetches weekly schedules for a specific practitioner when [doctorId] is supplied.
  @override
  Future<List<Map<String, dynamic>>> getDoctorSchedules({
    String? doctorId,
  }) async {
    final cleanId = doctorId?.trim() ?? '';
    if (cleanId.isEmpty) {
      return const [];
    }
    return getPractitionerAvailability(practitionerId: cleanId);
  }

  /// Configures weekly availability for a practitioner via
  /// `POST /practitioners/:id/availability`.
  @override
  Future<Map<String, dynamic>> saveDoctorSchedule({
    required Map<String, dynamic> scheduleData,
  }) async {
    final practitionerId =
        (scheduleData['practitionerId'] ??
                scheduleData['profesionalId'] ??
                scheduleData['doctor_id'] ??
                '')
            .toString()
            .trim();
    if (practitionerId.isEmpty) {
      throw ArgumentError(
        'practitionerId is required to configure practitioner availability.',
      );
    }

    final payload = <String, dynamic>{
      'dayOfWeek':
          scheduleData['dayOfWeek'] ??
          scheduleData['diaSemana'] ??
          scheduleData['day_of_week'],
      'startTime':
          (scheduleData['startTime'] ??
                  scheduleData['horaInicio'] ??
                  scheduleData['start_time'] ??
                  '')
              .toString()
              .trim(),
      'endTime':
          (scheduleData['endTime'] ??
                  scheduleData['horaFin'] ??
                  scheduleData['end_time'] ??
                  '')
              .toString()
              .trim(),
      'slotDurationMinutes':
          scheduleData['slotDurationMinutes'] ??
          scheduleData['duracionTurnoMinutos'] ??
          scheduleData['duration_minutes'] ??
          30,
      'office': (scheduleData['office'] ?? scheduleData['consultorio'] ?? '')
          .toString()
          .trim(),
      'isActive':
          scheduleData['isActive'] ??
          scheduleData['activo'] ??
          scheduleData['is_active'] ??
          true,
    };

    final response = await _apiClient.dio.post<dynamic>(
      '/practitioners/$practitionerId/availability',
      data: payload,
    );
    final unwrapped = ApiClient.unwrapData(response.data);
    if (unwrapped is Map) {
      return Map<String, dynamic>.from(unwrapped);
    }
    return {...payload, 'practitionerId': practitionerId};
  }

  /// Fetches available time slots from `GET /availability`.
  @override
  Future<List<Map<String, dynamic>>> getAvailableTimeSlots({
    required String doctorId,
    required String date,
  }) async {
    final isoDate = normalizeToIsoDate(date);
    final response = await _apiClient.dio.get<dynamic>(
      '/availability',
      queryParameters: {'practitionerId': doctorId, 'date': isoDate},
    );
    return _unwrapMapList(
      response.data,
      fallbackKeys: const ['slots', 'horarios', 'disponibles', 'items'],
    );
  }

  /// Fetches appointments via `GET /appointments` (administrative role),
  /// `GET /practitioners/me/appointments` (practitioner role),
  /// or `GET /appointments/my` (patient role, with 403 fallback to `/appointments`).
  @override
  Future<List<Map<String, dynamic>>> getScheduledAppointments() async {
    if (_preferGlobalAppointments?.call() == true) {
      return _fetchGlobalAppointments();
    }
    if (_preferPractitionerAppointments?.call() == true) {
      return _fetchPractitionerAppointments();
    }

    try {
      final response = await _apiClient.dio.get<dynamic>(
        '/appointments/my',
        queryParameters: const {'limit': 50},
      );
      return _unwrapMapList(
        response.data,
        fallbackKeys: const ['appointments', 'citas', 'items', 'docs'],
      );
    } on DioException catch (e) {
      if (e.error is ForbiddenException || e.response?.statusCode == 403) {
        return _fetchGlobalAppointments();
      }
      _rethrowApiException(e);
    } on ForbiddenException {
      return _fetchGlobalAppointments();
    }
  }

  Future<List<Map<String, dynamic>>> _fetchPractitionerAppointments() async {
    try {
      final response = await _apiClient.dio.get<dynamic>(
        '/practitioners/me/appointments',
        queryParameters: const {'limit': 100},
      );
      return _unwrapMapList(
        response.data,
        fallbackKeys: const ['appointments', 'citas', 'items', 'docs'],
      );
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  Future<List<Map<String, dynamic>>> _fetchGlobalAppointments() async {
    try {
      final response = await _apiClient.dio.get<dynamic>(
        '/appointments',
        queryParameters: const {'limit': 100},
      );
      return _unwrapMapList(
        response.data,
        fallbackKeys: const ['appointments', 'citas', 'items', 'docs'],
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

  /// Books an appointment atomically via `POST /appointments`.
  @override
  Future<Map<String, dynamic>> createAppointment({
    required Map<String, dynamic> appointmentData,
  }) async {
    final doctorMap = appointmentData['doctor'] is Map
        ? Map<String, dynamic>.from(appointmentData['doctor'] as Map)
        : const <String, dynamic>{};

    final practitionerId =
        (appointmentData['practitionerId'] ??
                appointmentData['profesionalId'] ??
                doctorMap['id'] ??
                doctorMap['_id'] ??
                '')
            .toString();

    final patientId =
        (appointmentData['patientId'] ??
                appointmentData['patient_id'] ??
                appointmentData['pacienteId'] ??
                '')
            .toString()
            .trim();

    final parsedDateTime = _parseLegacyDateTime(
      appointmentData['date_time']?.toString() ?? '',
    );
    final date = normalizeToIsoDate(
      appointmentData['date']?.toString() ??
          appointmentData['fecha']?.toString() ??
          parsedDateTime.date,
    );
    final startTime =
        (appointmentData['startTime'] ??
                appointmentData['horaInicio'] ??
                parsedDateTime.startTime)
            .toString()
            .trim();
    final endTime =
        appointmentData['endTime']?.toString().trim().isNotEmpty == true
        ? appointmentData['endTime'].toString().trim()
        : (appointmentData['horaFin']?.toString().trim().isNotEmpty == true
              ? appointmentData['horaFin'].toString().trim()
              : _addMinutes(startTime, 30));

    final specialty =
        (appointmentData['specialty'] ??
                appointmentData['especialidad'] ??
                doctorMap['specialty'] ??
                '')
            .toString()
            .trim();
    final office =
        (appointmentData['office'] ?? appointmentData['consultorio'] ?? '')
            .toString()
            .trim();

    final payload = <String, dynamic>{
      if (patientId.isNotEmpty) 'patientId': patientId,
      'practitionerId': practitionerId,
      'date': date,
      'startTime': startTime,
      'endTime': endTime,
      if (specialty.isNotEmpty) 'specialty': specialty,
      if (office.isNotEmpty) 'office': office,
    };

    final response = await _apiClient.dio.post<dynamic>(
      '/appointments',
      data: payload,
    );
    final data = ApiClient.unwrapData(response.data);
    if (data is Map) {
      return Map<String, dynamic>.from(data);
    }
    throw StateError('Unexpected /appointments creation response format.');
  }

  /// Reschedules or updates an appointment via `PATCH /appointments/:id`.
  @override
  Future<Map<String, dynamic>> rescheduleOrUpdateAppointment({
    required String appointmentId,
    required Map<String, dynamic> updates,
  }) async {
    final cleanId = appointmentId.trim();
    if (cleanId.isEmpty) {
      throw ArgumentError('appointmentId is required.');
    }

    final payload = <String, dynamic>{
      if (updates['date'] != null &&
          updates['date'].toString().trim().isNotEmpty)
        'date': normalizeToIsoDate(updates['date'].toString()),
      if (updates['startTime'] != null &&
          updates['startTime'].toString().trim().isNotEmpty)
        'startTime': updates['startTime'].toString().trim(),
      if (updates['endTime'] != null &&
          updates['endTime'].toString().trim().isNotEmpty)
        'endTime': updates['endTime'].toString().trim(),
      if (updates['practitionerId'] != null &&
          updates['practitionerId'].toString().trim().isNotEmpty)
        'practitionerId': updates['practitionerId'].toString().trim(),
      if (updates['office'] != null &&
          updates['office'].toString().trim().isNotEmpty)
        'office': updates['office'].toString().trim(),
      if (updates['specialty'] != null &&
          updates['specialty'].toString().trim().isNotEmpty)
        'specialty': updates['specialty'].toString().trim(),
      if (updates['status'] != null &&
          updates['status'].toString().trim().isNotEmpty)
        'status': updates['status'].toString().trim(),
    };

    try {
      final response = await _apiClient.dio.patch<dynamic>(
        '/appointments/$cleanId',
        data: payload,
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'_id': cleanId, ...payload};
    } on DioException catch (e) {
      if (e.error is ConflictException) {
        throw e.error as ConflictException;
      }
      if (e.response?.statusCode == 409) {
        final responseData = e.response?.data;
        final serverMessage =
            responseData is Map && responseData['message'] is String
            ? (responseData['message'] as String).trim()
            : null;
        throw ConflictException(
          message: (serverMessage != null && serverMessage.isNotEmpty)
              ? serverMessage
              : 'El horario o profesional seleccionado presenta un conflicto.',
          data: responseData,
        );
      }
      rethrow;
    }
  }

  /// Cancels an appointment via `PATCH /appointments/:id/cancel`.
  @override
  Future<Map<String, dynamic>> cancelAppointment({
    required String appointmentId,
    String? cancellationReason,
  }) async {
    try {
      final trimmedReason = cancellationReason?.trim() ?? '';
      final response = await _apiClient.dio.patch<dynamic>(
        '/appointments/$appointmentId/cancel',
        data: trimmedReason.isNotEmpty
            ? <String, dynamic>{'cancellationReason': trimmedReason}
            : null,
      );
      final data = ApiClient.unwrapData(response.data);
      if (data is Map) {
        return Map<String, dynamic>.from(data);
      }
      return {'_id': appointmentId, 'status': 'cancelled'};
    } on DioException catch (e) {
      _rethrowApiException(e);
    }
  }

  /// Normalizes dates such as `DD / MM / YYYY` or ISO timestamps into `YYYY-MM-DD`.
  static String normalizeToIsoDate(String rawDate) {
    final trimmed = rawDate.trim();
    final isoMatch = RegExp(r'^(\d{4}-\d{2}-\d{2})').firstMatch(trimmed);
    if (isoMatch != null) {
      return isoMatch.group(1)!;
    }

    final dmyMatch = RegExp(r'^(\d{1,2})\s*/\s*(\d{1,2})\s*/\s*(\d{4})')
        .firstMatch(trimmed);
    if (dmyMatch != null) {
      final day = dmyMatch.group(1)!.padLeft(2, '0');
      final month = dmyMatch.group(2)!.padLeft(2, '0');
      final year = dmyMatch.group(3)!;
      return '$year-$month-$day';
    }

    return trimmed;
  }

  List<Map<String, dynamic>> _unwrapMapList(
    dynamic responseData, {
    required List<String> fallbackKeys,
  }) {
    final directList = ApiClient.unwrapList(responseData);
    if (directList.isNotEmpty) return directList;

    final unwrapped = ApiClient.unwrapData(responseData);
    if (unwrapped is Map) {
      for (final key in fallbackKeys) {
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

  ({String date, String startTime}) _parseLegacyDateTime(String raw) {
    if (!raw.contains('-')) {
      return (date: raw.trim(), startTime: '09:00');
    }
    final parts = raw.split('-');
    final datePart = parts.first.trim();
    final rawTime = parts.length > 1 ? parts[1].trim() : '09:00';
    final cleanTime = rawTime.replaceAll(RegExp(r'[^0-9:]'), '');
    return (
      date: datePart,
      startTime: cleanTime.isNotEmpty ? cleanTime : '09:00',
    );
  }

  Map<String, dynamic>? _normalizePractitionerPayload(
    dynamic data, {
    Map<String, dynamic>? fallbackInput,
  }) {
    if (data is! Map) return null;
    final root = Map<String, dynamic>.from(data);
    final nestedPractitioner = root['practitioner'];
    final normalized = nestedPractitioner is Map
        ? Map<String, dynamic>.from(nestedPractitioner)
        : Map<String, dynamic>.from(root);

    void mergeUserFields(dynamic rawUser) {
      if (rawUser is! Map) return;
      final userMap = Map<String, dynamic>.from(rawUser);
      for (final key in const [
        'firstName',
        'lastName',
        'nombre',
        'apellido',
        'name',
        'email',
        'photo_url',
        'photoUrl',
        'foto_url',
      ]) {
        final current = (normalized[key] ?? '').toString().trim();
        final candidate = (userMap[key] ?? '').toString().trim();
        if (current.isEmpty && candidate.isNotEmpty) {
          normalized[key] = candidate;
        }
      }
      normalized.putIfAbsent('user', () => userMap);
    }

    mergeUserFields(root['user']);
    mergeUserFields(normalized['user']);
    mergeUserFields(normalized['userId']);
    mergeUserFields(root['userId']);

    if (fallbackInput != null) {
      for (final key in const [
        'firstName',
        'lastName',
        'licenseNumber',
        'email',
      ]) {
        final current = (normalized[key] ?? '').toString().trim();
        final fallback = (fallbackInput[key] ?? '').toString().trim();
        if (current.isEmpty && fallback.isNotEmpty) {
          normalized[key] = fallback;
        }
      }
      final currentSpecialties = normalized['specialties'];
      final fallbackSpecialties = fallbackInput['specialties'];
      if ((currentSpecialties is! List || currentSpecialties.isEmpty) &&
          fallbackSpecialties is List &&
          fallbackSpecialties.isNotEmpty) {
        normalized['specialties'] = List<String>.from(
          fallbackSpecialties.map((e) => e.toString()),
        );
      }
      if (normalized['isActive'] == null && fallbackInput['isActive'] != null) {
        normalized['isActive'] = fallbackInput['isActive'];
      }
    }

    return normalized;
  }

  String _addMinutes(String hhmm, int minutesToAdd) {
    final parts = hhmm.split(':');
    if (parts.length != 2) return hhmm;
    final hour = int.tryParse(parts[0]) ?? 9;
    final minute = int.tryParse(parts[1]) ?? 0;
    final total = hour * 60 + minute + minutesToAdd;
    final nextHour = (total ~/ 60) % 24;
    final nextMinute = total % 60;
    return '${nextHour.toString().padLeft(2, '0')}:${nextMinute.toString().padLeft(2, '0')}';
  }
}
