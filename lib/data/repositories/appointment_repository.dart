import 'dart:async';
import 'dart:convert';

import '../../core/platform/app_capabilities.dart';
import '../../core/services/crypto_isolate_service.dart';
import '../../core/time/clock.dart';
import '../../core/utils/sync_time_formatter.dart';
import '../../domain/models/appointment.dart';
import '../../domain/models/doctor.dart';
import '../../domain/models/doctor_schedule.dart';
import '../../domain/models/time_slot.dart';
import '../local/appointments_dao.dart';
import '../services/appointment_service.dart';
import '../services/clinical_draft_storage.dart';
import '../services/http_appointment_service.dart';
import '../services/patient_encrypted_storage.dart';
import '../services/preferences_service.dart';

class AppointmentRepository {
  AppointmentRepository({
    required AppointmentService service,
    AppCapabilities? capabilities,
    ClinicalDraftStorage? draftStorage,
    PatientEncryptedStorage? encryptedStorage,
    AppointmentsDao? appointmentsDao,
    CryptoIsolateService? cryptoService,
    PreferencesService? preferencesService,
    Clock clock = Clock.system,
    Stream<List<Appointment>>? appointmentsStreamOverride,
  }) : _service = service,
       _capabilities = capabilities,
       _draftStorage = draftStorage,
       _encryptedStorage = encryptedStorage,
       _appointmentsDao = appointmentsDao,
       _cryptoService = cryptoService,
       _preferencesService = preferencesService,
       _clock = clock,
       _appointmentsStreamOverride = appointmentsStreamOverride;

  final AppointmentService _service;
  final AppCapabilities? _capabilities;
  final ClinicalDraftStorage? _draftStorage;
  final PatientEncryptedStorage? _encryptedStorage;
  final AppointmentsDao? _appointmentsDao;
  final CryptoIsolateService? _cryptoService;
  final PreferencesService? _preferencesService;
  final Clock _clock;
  final Stream<List<Appointment>>? _appointmentsStreamOverride;

  CryptoIsolateService get _effectiveCrypto =>
      _cryptoService ?? const CryptoIsolateService();
  List<Doctor>? _cachedDoctors;
  List<Appointment>? _cachedAppointments;
  List<DoctorSchedule>? _cachedSchedules;
  List<String>? _cachedSpecialties;
  AppointmentDraft? _memoryBookingDraft;
  final Map<String, List<TimeSlot>> _cachedSlotsByKey = {};

  /// Continuous stream of the schedule and appointment monitor.
  ///
  /// Periodically polls or emits the updated list of scheduled appointments,
  /// applying `.distinct()` to prevent duplicate state emissions.
  Stream<List<Appointment>> watchScheduledAppointments({
    Duration pollInterval = const Duration(seconds: 10),
  }) {
    final streamOverride = _appointmentsStreamOverride;
    if (streamOverride != null) {
      return streamOverride.distinct();
    }

    return Stream.periodic(pollInterval)
        .asyncMap((_) => getScheduledAppointments(forceRefresh: true))
        .distinct((prev, curr) {
          if (prev.length != curr.length) return false;
          for (var i = 0; i < prev.length; i++) {
            final a = prev[i];
            final b = curr[i];
            if (a.id != b.id ||
                a.status != b.status ||
                a.dateTime != b.dateTime ||
                a.office != b.office ||
                a.branch != b.branch ||
                a.doctor.id != b.doctor.id ||
                a.isUpcoming != b.isUpcoming) {
              return false;
            }
          }
          return true;
        });
  }

  /// Clears all cached doctors, schedules, specialties, slots, appointments, and drafts.
  void clearCache() {
    _cachedDoctors = null;
    _cachedAppointments = null;
    _cachedSchedules = null;
    _cachedSpecialties = null;
    _memoryBookingDraft = null;
    _cachedSlotsByKey.clear();
  }

  /// Clears in-memory cache, SQLite DAO, and encrypted appointment storage.
  Future<void> clearAllStorage() async {
    clearCache();
    await _appointmentsDao?.clear();
    await _encryptedStorage?.clearAppointments();
  }

  /// Retrieves the timestamp of the last appointment sync with the backend.
  Future<DateTime?> getLastSyncTime() async {
    final prefSync = await _preferencesService?.getLastSyncAppointments();
    if (prefSync != null) {
      return prefSync;
    }
    return _encryptedStorage?.loadLastSync('appointments');
  }

  /// Retrieves the formatted synchronization timestamp:
  /// `"Última sincronización: DD/MM/AAAA a las HH:MM hs"`.
  Future<String?> getLastSyncFormatted() async {
    final time = await getLastSyncTime();
    if (time == null) return null;
    return SyncTimeFormatter.format(time);
  }

  Future<void> saveBookingDraft(AppointmentDraft draft) async {
    _memoryBookingDraft = draft;
    final storage = _draftStorage;
    if (storage != null) {
      await storage.saveDraft('booking_draft', jsonEncode(draft.toJson()));
    }
  }

  Future<AppointmentDraft?> loadBookingDraft() async {
    if (_memoryBookingDraft != null) return _memoryBookingDraft;
    final storage = _draftStorage;
    if (storage != null) {
      final raw = await storage.loadDraft('booking_draft');
      if (raw != null) {
        try {
          final draft = AppointmentDraft.fromJson(
            jsonDecode(raw) as Map<String, dynamic>,
          );
          _memoryBookingDraft = draft;
          return draft;
        } catch (_) {}
      }
    }
    return null;
  }

  Future<void> clearBookingDraft() async {
    _memoryBookingDraft = null;
    final storage = _draftStorage;
    if (storage != null) {
      await storage.clearDraft('booking_draft');
    }
  }

  Future<List<String>> getSpecialties({bool forceRefresh = false}) async {
    final cached = _cachedSpecialties;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    try {
      final specialties = await _service.getSpecialties();
      _cachedSpecialties = specialties;
      return specialties;
    } catch (_) {
      return cached ?? [];
    }
  }

  Future<List<Doctor>> getAvailableDoctors({bool forceRefresh = false}) async {
    final cached = _cachedDoctors;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    try {
      final raw = await _service.getAvailableDoctors();
      final doctors = raw.map(_mapDoctor).toList();

      _cachedDoctors = doctors;
      return doctors;
    } catch (_) {
      return cached ?? [];
    }
  }

  /// Fetches a single practitioner profile by [practitionerId].
  Future<Doctor> getPractitionerById(String practitionerId) async {
    final raw = await _service.getPractitionerById(
      practitionerId: practitionerId,
    );
    return _mapDoctor(raw);
  }

  /// Registers a new healthcare practitioner (`POST /practitioners`) and refreshes cache.
  Future<Doctor> createPractitioner({
    required String email,
    required String password,
    required String licenseNumber,
    required String firstName,
    required String lastName,
    required List<String> specialties,
    bool isActive = true,
  }) async {
    final raw = await _service.createPractitioner(
      practitionerData: {
        'email': email.trim().toLowerCase(),
        'password': password,
        'licenseNumber': licenseNumber.trim(),
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'specialties': specialties,
        'isActive': isActive,
      },
    );
    final created = _mapDoctor(raw);
    final cached = _cachedDoctors;
    if (cached != null) {
      _cachedDoctors = [
        ...cached.where((doc) => doc.id != created.id),
        created,
      ];
    }
    _cachedSpecialties = null;
    return created;
  }

  /// Updates an existing healthcare practitioner (`PUT /practitioners/:id`).
  Future<Doctor> updatePractitioner({
    required String practitionerId,
    String? email,
    String? licenseNumber,
    String? firstName,
    String? lastName,
    List<String>? specialties,
    bool? isActive,
  }) async {
    final raw = await _service.updatePractitioner(
      practitionerId: practitionerId,
      practitionerData: {
        if (email != null) 'email': email.trim().toLowerCase(),
        if (licenseNumber != null) 'licenseNumber': licenseNumber.trim(),
        if (firstName != null) 'firstName': firstName.trim(),
        if (lastName != null) 'lastName': lastName.trim(),
        'specialties': ?specialties,
        'isActive': ?isActive,
      },
    );
    final updated = _mapDoctor(raw);
    final cached = _cachedDoctors;
    if (cached != null) {
      _cachedDoctors = cached
          .map((doc) => doc.id == practitionerId ? updated : doc)
          .toList();
    }
    _cachedSpecialties = null;
    return updated;
  }

  /// Fetches weekly availability rules for [practitionerId] (`GET /practitioners/:id/availability`).
  Future<List<DoctorSchedule>> getPractitionerAvailability(
    String practitionerId,
  ) async {
    final raw = await _service.getPractitionerAvailability(
      practitionerId: practitionerId,
    );
    return List.unmodifiable(raw.map(_mapDoctorSchedule));
  }

  Future<List<Doctor>> getDoctorsBySpecialty(String? specialty) async {
    final allDoctors = await getAvailableDoctors();
    final activeDoctors = allDoctors.where((d) => d.isActive).toList();

    if (specialty == null || specialty.trim().isEmpty || specialty == 'Todas') {
      return activeDoctors;
    }

    final query = specialty.trim().toLowerCase();
    return activeDoctors.where((doctor) {
      return doctor.allSpecialties.any((s) => s.trim().toLowerCase() == query);
    }).toList();
  }

  Future<List<DoctorSchedule>> getDoctorSchedules({
    String? doctorId,
    bool forceRefresh = false,
  }) async {
    var schedules = _cachedSchedules;
    final canUseCachedSchedules =
        schedules != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable));
    if (!canUseCachedSchedules) {
      final raw = await _service.getDoctorSchedules();
      schedules = raw.map(_mapDoctorSchedule).toList();
      _cachedSchedules = schedules;
    }
    if (doctorId == null || doctorId.isEmpty) {
      return List.unmodifiable(schedules);
    }
    return List.unmodifiable(
      schedules.where((schedule) => schedule.doctorId == doctorId),
    );
  }

  Future<DoctorSchedule> saveDoctorSchedule({
    required DoctorSchedule schedule,
  }) async {
    final raw = await _service.saveDoctorSchedule(
      scheduleData: {
        'id': schedule.id,
        'practitionerId': schedule.doctorId,
        'profesionalId': schedule.doctorId,
        'dayOfWeek': schedule.dayOfWeek,
        'diaSemana': schedule.dayOfWeek,
        'startTime': schedule.startTime,
        'horaInicio': schedule.startTime,
        'endTime': schedule.endTime,
        'horaFin': schedule.endTime,
        'slotDurationMinutes': schedule.slotDurationMinutes,
        'duracionTurnoMinutos': schedule.slotDurationMinutes,
        'office': schedule.office,
        'consultorio': schedule.office,
        'isActive': schedule.isActive,
        'activo': schedule.isActive,
      },
    );
    final savedSchedule = _mapDoctorSchedule(raw);
    final cached = _cachedSchedules;
    if (cached == null) {
      _cachedSchedules = [savedSchedule];
    } else {
      final index = cached.indexWhere((item) => item.id == savedSchedule.id);
      if (index == -1) {
        _cachedSchedules = [...cached, savedSchedule];
      } else {
        final updated = List<DoctorSchedule>.from(cached);
        updated[index] = savedSchedule;
        _cachedSchedules = updated;
      }
    }
    return savedSchedule;
  }

  Future<List<TimeSlot>> getAvailableSlots({
    required String doctorId,
    required String date,
  }) async {
    final rawSlots = await _service.getAvailableTimeSlots(
      doctorId: doctorId,
      date: date,
    );

    final slots = rawSlots.map(_mapTimeSlot).toList();
    final normalizedDate = HttpAppointmentService.normalizeToIsoDate(date);
    _cachedSlotsByKey['$doctorId|$normalizedDate'] = slots;
    return slots;
  }

  Future<List<Appointment>> getScheduledAppointments({
    bool forceRefresh = false,
  }) async {
    final cached = _cachedAppointments;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    try {
      final raw = await _service.getScheduledAppointments();
      final appointments = raw.map(_mapAppointment).toList();

      _cachedAppointments = appointments;
      await _persistAppointmentsLocally(appointments);
      await _encryptedStorage?.saveAppointments(appointments);
      return appointments;
    } catch (_) {
      final daoAppointments = await _loadAppointmentsFromDao();
      if (daoAppointments.isNotEmpty) {
        _cachedAppointments = daoAppointments;
        return daoAppointments;
      }
      final local = await _encryptedStorage?.loadAppointments();
      if (local != null && local.isNotEmpty) {
        _cachedAppointments = local;
        return local;
      }
      if (cached != null) {
        return cached;
      }
      rethrow;
    }
  }

  Future<void> _persistAppointmentsLocally(
    List<Appointment> appointments,
  ) async {
    final dao = _appointmentsDao;
    final now = _clock.now();
    if (dao != null) {
      final records = <CachedAppointmentRecord>[];
      for (final appointment in appointments) {
        final encryptedPayload = await _effectiveCrypto.encrypt(
          jsonEncode(appointment.toJson()),
        );
        records.add(
          CachedAppointmentRecord(
            id: appointment.id,
            patientId: appointment.patientId,
            doctorId: appointment.doctor.id,
            doctorName: appointment.doctor.name,
            branch: appointment.branch,
            dateTime: appointment.dateTime,
            status: appointment.status.name,
            isUpcoming: appointment.isUpcoming,
            scheduledAt: appointment.scheduledDateTime,
            updatedAt: now,
            encryptedPayload: encryptedPayload,
          ),
        );
      }
      await dao.replaceAll(records);
    }
    await _preferencesService?.setLastSyncAppointments(now);
  }

  Future<List<Appointment>> _loadAppointmentsFromDao() async {
    final dao = _appointmentsDao;
    if (dao == null) {
      return const [];
    }
    final records = await dao.getAll();
    if (records.isEmpty) {
      return const [];
    }
    final result = <Appointment>[];
    for (final record in records) {
      try {
        final jsonText = await _effectiveCrypto.decrypt(
          record.encryptedPayload,
        );
        final map = jsonDecode(jsonText) as Map<String, dynamic>;
        result.add(Appointment.fromJson(map));
      } catch (_) {
        // Ignore entries encrypted with a cleared/rotated key.
      }
    }
    return result;
  }

  Future<List<Appointment>> getUpcomingAppointments() async {
    final all = await getScheduledAppointments();
    return all
        .where((a) => a.status == AppointmentStatus.booked && a.isUpcoming)
        .toList();
  }

  Future<List<Appointment>> getPastAppointments() async {
    final all = await getScheduledAppointments();
    return all
        .where((a) => a.status != AppointmentStatus.booked || !a.isUpcoming)
        .toList();
  }

  Future<Appointment> bookAppointment({
    required Doctor doctor,
    required String dateTime,
    String? patientId,
    String? reason,
  }) async {
    final parsed = _parseDateAndTime(dateTime);
    final matchedSlot = _findCachedSlot(
      doctorId: doctor.id,
      isoDate: parsed.isoDate,
      startTime: parsed.startTime,
    );

    final rawResponse = await _service.createAppointment(
      appointmentData: {
        'doctor': {
          'id': doctor.id,
          'name': doctor.name,
          'specialty': doctor.specialty,
          'branch': doctor.branch,
          'photo_url': doctor.photoUrl,
          'licenseNumber': doctor.medicalLicense,
          'matricula': doctor.medicalLicense,
          'isActive': doctor.isActive,
          'is_active': doctor.isActive,
          'specialties': doctor.specialties,
        },
        'practitionerId': doctor.id,
        'profesionalId': doctor.id,
        'date': parsed.isoDate,
        'fecha': parsed.isoDate,
        'startTime': parsed.startTime,
        'horaInicio': parsed.startTime,
        if (matchedSlot != null && matchedSlot.endTime.isNotEmpty) ...{
          'endTime': matchedSlot.endTime,
          'horaFin': matchedSlot.endTime,
        },
        if (matchedSlot != null && matchedSlot.office.isNotEmpty) ...{
          'office': matchedSlot.office,
          'consultorio': matchedSlot.office,
        },
        'specialty': doctor.specialty,
        'especialidad': doctor.specialty,
        'patientId': ?patientId,
        'patient_id': ?patientId,
        'reason': ?reason,
        'date_time': dateTime,
        'branch': doctor.branch,
      },
    );

    final mapped = _mapAppointment(rawResponse);
    final newAppointment = mapped.doctor.name.isEmpty
        ? mapped.copyWith(doctor: doctor)
        : mapped;

    if (_cachedAppointments != null) {
      _cachedAppointments = [newAppointment, ..._cachedAppointments!];
    } else {
      _cachedAppointments = [newAppointment];
    }

    return newAppointment;
  }

  /// Reschedules or updates an appointment (`PATCH /appointments/:id`).
  Future<Appointment> rescheduleAppointment({
    required String appointmentId,
    String? date,
    String? startTime,
    String? endTime,
    String? practitionerId,
    String? office,
    String? specialty,
    AppointmentStatus? status,
  }) async {
    final updates = <String, dynamic>{
      'date': ?date,
      'startTime': ?startTime,
      'endTime': ?endTime,
      'practitionerId': ?practitionerId,
      'office': ?office,
      'specialty': ?specialty,
      if (status != null) 'status': status.name,
    };

    final rawResponse = await _service.rescheduleOrUpdateAppointment(
      appointmentId: appointmentId,
      updates: updates,
    );
    final mapped = _mapAppointment(rawResponse);

    final cached = _cachedAppointments;
    if (cached != null) {
      final index = cached.indexWhere((a) => a.id == appointmentId);
      if (index != -1) {
        final existing = cached[index];
        final merged = mapped.doctor.name.isEmpty && practitionerId == null
            ? mapped.copyWith(doctor: existing.doctor)
            : mapped;
        final nextCache = List<Appointment>.from(cached);
        nextCache[index] = merged;
        _cachedAppointments = nextCache;
        return merged;
      }
    }

    return mapped;
  }

  Future<Appointment> cancelAppointment(
    String appointmentId, {
    String? cancellationReason,
  }) async {
    final rawResponse = await _service.cancelAppointment(
      appointmentId: appointmentId,
      cancellationReason: cancellationReason,
    );

    final current = await getScheduledAppointments();
    final index = current.indexWhere((a) => a.id == appointmentId);
    if (index == -1) {
      throw StateError('Appointment not found for cancellation.');
    }

    final rawStatus =
        (rawResponse['status'] ?? rawResponse['estado'] ?? 'cancelled')
            .toString()
            .toLowerCase();
    final isCancelled =
        rawStatus == 'cancelled' ||
        rawStatus == 'cancelada' ||
        rawStatus == 'cancelado';

    final updated = current[index].copyWith(
      status: isCancelled ? AppointmentStatus.cancelled : current[index].status,
      isUpcoming: false,
    );

    final newCache = List<Appointment>.from(current);
    newCache[index] = updated;
    _cachedAppointments = newCache;
    await _persistAppointmentsLocally(newCache);
    await _encryptedStorage?.saveAppointments(newCache);

    return updated;
  }

  DoctorSchedule _mapDoctorSchedule(Map<String, dynamic> map) {
    return DoctorSchedule(
      id: (map['_id'] ?? map['id'] ?? '').toString(),
      doctorId:
          (map['practitionerId'] ??
                  map['profesionalId'] ??
                  map['doctor_id'] ??
                  '')
              .toString(),
      dayOfWeek:
          ((map['dayOfWeek'] ?? map['diaSemana'] ?? map['day_of_week'] ?? 0)
                  as num)
              .toInt(),
      startTime:
          (map['startTime'] ?? map['horaInicio'] ?? map['start_time'] ?? '')
              .toString(),
      endTime: (map['endTime'] ?? map['horaFin'] ?? map['end_time'] ?? '')
          .toString(),
      slotDurationMinutes:
          ((map['slotDurationMinutes'] ??
                      map['duracionTurnoMinutos'] ??
                      map['duration_minutes'] ??
                      0)
                  as num)
              .toInt(),
      office: (map['office'] ?? map['consultorio'] ?? '').toString(),
      isActive:
          (map['isActive'] ?? map['activo'] ?? map['is_active'] ?? true) ==
          true,
    );
  }

  Doctor _mapDoctor(Map<String, dynamic> docMap) {
    final nestedPractitioner = docMap['practitioner'];
    final source = nestedPractitioner is Map
        ? Map<String, dynamic>.from(nestedPractitioner)
        : docMap;

    final userMaps = <Map<String, dynamic>>[
      if (docMap['user'] is Map)
        Map<String, dynamic>.from(docMap['user'] as Map),
      if (source['user'] is Map)
        Map<String, dynamic>.from(source['user'] as Map),
      if (source['userId'] is Map)
        Map<String, dynamic>.from(source['userId'] as Map),
      if (docMap['userId'] is Map)
        Map<String, dynamic>.from(docMap['userId'] as Map),
    ];

    String pickField(List<String> keys) {
      for (final map in [source, ...userMaps, docMap]) {
        for (final key in keys) {
          final value = (map[key] ?? '').toString().trim();
          if (value.isNotEmpty) return value;
        }
      }
      return '';
    }

    final rawSpecialties =
        source['specialties'] ??
        source['especialidades'] ??
        docMap['specialties'] ??
        docMap['especialidades'];
    final specialtiesList = rawSpecialties is List
        ? rawSpecialties
              .map((e) => e.toString().trim())
              .where((e) => e.isNotEmpty)
              .toList()
        : <String>[];

    final firstName = pickField(const ['firstName', 'nombre']);
    final lastName = pickField(const ['lastName', 'apellido']);
    final explicitName = pickField(const ['name']);
    final combinedName = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');
    final resolvedName = explicitName.isNotEmpty && lastName.isEmpty
        ? explicitName
        : (combinedName.isNotEmpty ? combinedName : explicitName);

    final primarySpecialty =
        (source['specialty'] ??
                source['especialidad'] ??
                docMap['specialty'] ??
                docMap['especialidad'] ??
                (specialtiesList.isNotEmpty ? specialtiesList.first : ''))
            .toString()
            .trim();

    return Doctor(
      id: (source['_id'] ?? source['id'] ?? docMap['_id'] ?? docMap['id'] ?? '')
          .toString(),
      name: resolvedName,
      specialty: primarySpecialty,
      branch:
          (source['branch'] ??
                  source['sede'] ??
                  docMap['branch'] ??
                  'Sede Central')
              .toString(),
      photoUrl: pickField(const ['photo_url', 'photoUrl', 'foto_url']),
      medicalLicense:
          (source['licenseNumber'] ??
                  source['matricula'] ??
                  source['medical_license'] ??
                  docMap['licenseNumber'] ??
                  docMap['matricula'] ??
                  docMap['medical_license'] ??
                  '')
              .toString(),
      isActive:
          (source['isActive'] ??
              source['is_active'] ??
              source['activo'] ??
              docMap['isActive'] ??
              docMap['is_active'] ??
              docMap['activo'] ??
              true) ==
          true,
      specialties: specialtiesList.isNotEmpty ? specialtiesList : null,
    );
  }

  TimeSlot _mapTimeSlot(Map<String, dynamic> m) {
    return TimeSlot(
      startTime: (m['startTime'] ?? m['horaInicio'] ?? m['start_time'] ?? '')
          .toString(),
      endTime: (m['endTime'] ?? m['horaFin'] ?? m['end_time'] ?? '').toString(),
      office: (m['office'] ?? m['consultorio'] ?? 'Consultorio').toString(),
      isAvailable:
          (m['available'] ?? m['disponible'] ?? m['is_available'] ?? true) ==
          true,
    );
  }

  Appointment _mapAppointment(Map<String, dynamic> m) {
    final rawDoctor = m['doctor'] ?? m['practitionerId'] ?? m['profesionalId'];
    final Map<String, dynamic> docMap;
    if (rawDoctor is Map) {
      docMap = Map<String, dynamic>.from(rawDoctor);
    } else {
      docMap = {
        'id': rawDoctor?.toString() ?? '',
        'specialty': (m['specialty'] ?? m['especialidad'] ?? '').toString(),
      };
    }

    var doc = _mapDoctor(docMap);
    final appointmentSpecialty = (m['specialty'] ?? m['especialidad'] ?? '')
        .toString()
        .trim();
    if (doc.specialty.isEmpty && appointmentSpecialty.isNotEmpty) {
      doc = doc.copyWith(specialty: appointmentSpecialty);
    }

    final rawStatus = (m['status'] ?? m['estado'] ?? '')
        .toString()
        .toLowerCase();
    final AppointmentStatus status;
    switch (rawStatus) {
      case 'booked':
      case 'confirmed':
      case 'confirmada':
      case 'confirmado':
      case 'reservada':
      case 'reservado':
        status = AppointmentStatus.booked;
        break;
      case 'attended':
      case 'finished':
      case 'finalizada':
      case 'finalizado':
      case 'completada':
      case 'atendida':
      case 'atendido':
        status = AppointmentStatus.attended;
        break;
      case 'cancelled':
      case 'cancelada':
      case 'cancelado':
      default:
        status = AppointmentStatus.cancelled;
        break;
    }

    final isUpcoming = m['is_upcoming'] ?? m['proxima'];
    final bool parsedIsUpcoming;
    if (isUpcoming is bool) {
      parsedIsUpcoming = isUpcoming;
    } else {
      parsedIsUpcoming = status == AppointmentStatus.booked;
    }

    final rawPatient =
        m['patientId'] ??
        m['paciente_id'] ??
        m['pacienteId'] ??
        m['patient_id'];
    final resolvedPatientId = rawPatient is Map
        ? (rawPatient['_id'] ?? rawPatient['id'] ?? '').toString()
        : (rawPatient ?? '').toString();

    final explicitDateTime =
        (m['date_time'] ?? m['dateTime'] ?? m['fecha_hora'] ?? '')
            .toString()
            .trim();
    final resolvedDateTime = explicitDateTime.isNotEmpty
        ? explicitDateTime
        : _formatBackendDateTime(
            date: (m['date'] ?? m['fecha'] ?? '').toString(),
            startTime: (m['startTime'] ?? m['horaInicio'] ?? '').toString(),
          );

    return Appointment(
      id: (m['_id'] ?? m['id'] ?? '').toString(),
      doctor: doc,
      patientId: resolvedPatientId,
      reason: (m['reason'] ?? m['motivo'] ?? '').toString(),
      dateTime: resolvedDateTime,
      office: (m['office'] ?? m['consultorio'] ?? '').toString(),
      branch: (m['branch'] ?? m['sede'] ?? 'Sede Central').toString(),
      status: status,
      isUpcoming: parsedIsUpcoming,
    );
  }

  String _formatBackendDateTime({
    required String date,
    required String startTime,
  }) {
    final trimmedDate = date.trim();
    final isoMatch = RegExp(r'^(\d{4})-(\d{2})-(\d{2})')
        .firstMatch(trimmedDate);
    final formattedDate = isoMatch != null
        ? '${isoMatch.group(3)}/${isoMatch.group(2)}/${isoMatch.group(1)}'
        : trimmedDate;
    final cleanTime = startTime.trim();
    if (formattedDate.isEmpty) return cleanTime;
    if (cleanTime.isEmpty) return formattedDate;
    return '$formattedDate - $cleanTime hs';
  }

  ({String isoDate, String startTime}) _parseDateAndTime(String dateTime) {
    if (!dateTime.contains('-')) {
      return (
        isoDate: HttpAppointmentService.normalizeToIsoDate(dateTime),
        startTime: '',
      );
    }
    final parts = dateTime.split('-');
    final rawDate = parts.first.trim();
    final rawTime = parts.length > 1 ? parts[1].trim() : '';
    final cleanTime = rawTime.replaceAll(RegExp(r'[^0-9:]'), '');
    return (
      isoDate: HttpAppointmentService.normalizeToIsoDate(rawDate),
      startTime: cleanTime,
    );
  }

  TimeSlot? _findCachedSlot({
    required String doctorId,
    required String isoDate,
    required String startTime,
  }) {
    final slots = _cachedSlotsByKey['$doctorId|$isoDate'];
    if (slots == null || startTime.isEmpty) return null;
    for (final slot in slots) {
      if (slot.startTime == startTime) return slot;
    }
    return null;
  }
}
