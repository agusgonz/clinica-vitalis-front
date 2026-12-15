import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../core/time/clock.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../data/repositories/patient_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/doctor.dart';
import '../../../domain/models/patient.dart';
import '../../../domain/models/time_slot.dart';
import '../../core/enums/loading_status.dart';

enum AdminAppointmentsViewMode { hourlyGrid, weeklyCalendar }

/// Row/column bucket identifier for the hourly practitioner/office grid.
@immutable
class PractitionerOfficeColumn {
  const PractitionerOfficeColumn({
    required this.key,
    required this.doctorName,
    required this.office,
  });

  final String key;
  final String doctorName;
  final String office;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is PractitionerOfficeColumn &&
          other.key == key &&
          other.doctorName == doctorName &&
          other.office == office;

  @override
  int get hashCode => Object.hash(key, doctorName, office);
}

/// ViewModel for the integral real-time administrative appointments monitor.
class AdminAppointmentsViewModel extends ChangeNotifier {
  AdminAppointmentsViewModel({
    required AppointmentRepository appointmentRepository,
    required PatientRepository patientRepository,
    ClinicalEventBus? eventBus,
    Clock clock = Clock.system,
    Duration requestTimeout = const Duration(seconds: 10),
  }) : _appointmentRepository = appointmentRepository,
       _patientRepository = patientRepository,
       _eventBus = eventBus,
       _clock = clock,
       _requestTimeout = requestTimeout {
    final now = _clock.now();
    final today = DateTime(now.year, now.month, now.day);
    _weekStart = today.subtract(Duration(days: today.weekday - 1));
    _eventSub = _eventBus?.on<ClinicalEvent>().listen((event) {
      switch (event) {
        case AppointmentBooked() ||
            AppointmentCancelled() ||
            ClinicalEncounterCreated() ||
            ExternalSyncRequested():
          load(forceRefresh: true);
        case SessionExpired() ||
            PatientRegistered() ||
            DoctorScheduleUpdated() ||
            MedicalRecordUpdated():
          break;
      }
    });
  }

  final AppointmentRepository _appointmentRepository;
  final PatientRepository _patientRepository;
  final ClinicalEventBus? _eventBus;
  final Clock _clock;
  final Duration _requestTimeout;

  StreamSubscription<ClinicalEvent>? _eventSub;
  StreamSubscription<List<Appointment>>? _realtimeSub;

  LoadingStatus _status = LoadingStatus.initial;
  LoadingStatus get status => _status;

  LoadingStatus _mutationStatus = LoadingStatus.initial;
  LoadingStatus get mutationStatus => _mutationStatus;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _mutationErrorMessage;
  String? get mutationErrorMessage => _mutationErrorMessage;

  AdminAppointmentsViewMode _viewMode = AdminAppointmentsViewMode.hourlyGrid;
  AdminAppointmentsViewMode get viewMode => _viewMode;

  List<Appointment> _appointments = [];
  List<Appointment> get appointments => List.unmodifiable(_appointments);

  List<Doctor> _doctors = [];
  List<Doctor> get doctors => List.unmodifiable(_doctors);

  List<Patient> _patients = [];
  List<Patient> get patients => List.unmodifiable(_patients);

  DateTime? _selectedDate;
  DateTime? get selectedDate => _selectedDate;

  late DateTime _weekStart;
  DateTime get weekStart => _weekStart;

  String? _selectedDoctorId;
  String? get selectedDoctorId => _selectedDoctorId;

  String _patientQuery = '';
  String get patientQuery => _patientQuery;

  AppointmentStatus? _selectedStatus;
  AppointmentStatus? get selectedStatus => _selectedStatus;

  bool get hasActiveFilters =>
      _selectedDate != null ||
      _selectedDoctorId != null ||
      _patientQuery.trim().isNotEmpty ||
      _selectedStatus != null;

  List<DateTime> get weekDays => List<DateTime>.unmodifiable(
    List.generate(7, (index) => _weekStart.add(Duration(days: index))),
  );

  Patient? patientFor(Appointment appointment) => _patients
      .where((patient) => patient.id == appointment.patientId)
      .firstOrNull;

  List<Appointment> get _appointmentsMatchingNonDateFilters {
    final query = _patientQuery.trim().toLowerCase();
    final filtered = _appointments.where((appointment) {
      if (_selectedDoctorId != null &&
          appointment.doctor.id != _selectedDoctorId) {
        return false;
      }
      if (_selectedStatus != null && appointment.status != _selectedStatus) {
        return false;
      }
      if (query.isNotEmpty) {
        final patient = patientFor(appointment);
        final searchable = [
          patient?.name ?? '',
          patient?.dni ?? '',
          appointment.patientId,
          appointment.reason,
        ].join(' ').toLowerCase();
        if (!searchable.contains(query)) return false;
      }
      return true;
    }).toList();

    filtered.sort((a, b) {
      final aDt = a.scheduledDateTime;
      final bDt = b.scheduledDateTime;
      if (aDt != null && bDt != null) return aDt.compareTo(bDt);
      return a.dateTime.compareTo(b.dateTime);
    });
    return filtered;
  }

  List<Appointment> get filteredAppointments {
    final base = _appointmentsMatchingNonDateFilters;
    final dateFilter = _selectedDate;
    if (dateFilter == null) return List.unmodifiable(base);
    return List.unmodifiable(
      base.where((appointment) {
        final dt = appointment.scheduledDateTime;
        if (dt == null) return false;
        return dt.year == dateFilter.year &&
            dt.month == dateFilter.month &&
            dt.day == dateFilter.day;
      }),
    );
  }

  List<Appointment> appointmentsForDay(DateTime day) {
    final dateFilter = _selectedDate;
    if (dateFilter != null &&
        (day.year != dateFilter.year ||
            day.month != dateFilter.month ||
            day.day != dateFilter.day)) {
      return const [];
    }
    return List.unmodifiable(
      _appointmentsMatchingNonDateFilters.where((appointment) {
        final dt = appointment.scheduledDateTime;
        if (dt == null) return false;
        return dt.year == day.year &&
            dt.month == day.month &&
            dt.day == day.day;
      }),
    );
  }

  List<PractitionerOfficeColumn> get gridColumns {
    final seen = <String, PractitionerOfficeColumn>{};
    for (final appointment in filteredAppointments) {
      final officeLabel = appointment.office.trim().isNotEmpty
          ? appointment.office.trim()
          : (appointment.branch.trim().isNotEmpty
                ? appointment.branch.trim()
                : 'Consultorio');
      final key = '${appointment.doctor.id}|$officeLabel';
      seen.putIfAbsent(
        key,
        () => PractitionerOfficeColumn(
          key: key,
          doctorName: appointment.doctor.name,
          office: officeLabel,
        ),
      );
    }
    final list = seen.values.toList()
      ..sort((a, b) => a.doctorName.compareTo(b.doctorName));
    return List.unmodifiable(list);
  }

  List<String> get gridTimeRows {
    final times = <String>{};
    for (final appointment in filteredAppointments) {
      times.add(formatTimeLabel(appointment));
    }
    final sorted = times.toList()..sort();
    return List.unmodifiable(sorted);
  }

  List<Appointment> appointmentsForCell(
    String timeRow,
    PractitionerOfficeColumn column,
  ) {
    return List.unmodifiable(
      filteredAppointments.where((appointment) {
        final officeLabel = appointment.office.trim().isNotEmpty
            ? appointment.office.trim()
            : (appointment.branch.trim().isNotEmpty
                  ? appointment.branch.trim()
                  : 'Consultorio');
        final key = '${appointment.doctor.id}|$officeLabel';
        return key == column.key && formatTimeLabel(appointment) == timeRow;
      }),
    );
  }

  String formatTimeLabel(Appointment appointment) {
    final dt = appointment.scheduledDateTime;
    if (dt != null) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    final parts = appointment.dateTime.split('-');
    if (parts.length > 1) {
      return parts.last.replaceAll(RegExp(r'(HS|hs|h|H)'), '').trim();
    }
    return '--:--';
  }

  void setViewMode(AdminAppointmentsViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
  }

  void setDateFilter(DateTime? date) {
    if (date == null) {
      _selectedDate = null;
    } else {
      final normalized = DateTime(date.year, date.month, date.day);
      _selectedDate = normalized;
      _weekStart = normalized.subtract(Duration(days: normalized.weekday - 1));
    }
    notifyListeners();
  }

  void shiftWeek(int deltaWeeks) {
    _weekStart = _weekStart.add(Duration(days: deltaWeeks * 7));
    notifyListeners();
  }

  void selectDoctorFilter(String? doctorId) {
    _selectedDoctorId = (doctorId == null || doctorId.isEmpty)
        ? null
        : doctorId;
    notifyListeners();
  }

  void setPatientQuery(String query) {
    _patientQuery = query;
    notifyListeners();
  }

  void selectStatusFilter(AppointmentStatus? status) {
    _selectedStatus = status;
    notifyListeners();
  }

  void clearFilters() {
    _selectedDate = null;
    _selectedDoctorId = null;
    _patientQuery = '';
    _selectedStatus = null;
    notifyListeners();
  }

  void startRealtimeMonitoring() {
    if (_realtimeSub != null) return;
    _realtimeSub = _appointmentRepository.watchScheduledAppointments().listen((
      updatedAppointments,
    ) {
      _appointments = updatedAppointments;
      if (_status == LoadingStatus.initial) {
        _status = LoadingStatus.success;
      }
      notifyListeners();
    }, onError: (_) {});
  }

  void stopRealtimeMonitoring() {
    _realtimeSub?.cancel();
    _realtimeSub = null;
  }

  Future<void> load({bool forceRefresh = false}) async {
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<Object>([
        _appointmentRepository.getScheduledAppointments(
          forceRefresh: forceRefresh,
        ),
        _appointmentRepository.getAvailableDoctors(forceRefresh: forceRefresh),
        _patientRepository.getPatients(forceRefresh: forceRefresh),
      ]).timeout(_requestTimeout);

      _appointments = results[0] as List<Appointment>;
      _doctors = results[1] as List<Doctor>;
      _patients = results[2] as List<Patient>;
      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar la agenda de turnos.';
      _status = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  /// Fetches available slots for a given practitioner and ISO date (`YYYY-MM-DD`).
  Future<List<TimeSlot>> loadSlotsForReschedule({
    required String doctorId,
    required String isoDate,
  }) async {
    try {
      return await _appointmentRepository
          .getAvailableSlots(doctorId: doctorId, date: isoDate)
          .timeout(_requestTimeout);
    } catch (_) {
      return const [];
    }
  }

  /// Creates a manual counter appointment (`POST /appointments`).
  Future<bool> createCounterAppointment({
    required Doctor doctor,
    required String dateTime,
    required String patientId,
    String? reason,
  }) async {
    if (_mutationStatus == LoadingStatus.loading) return false;
    _mutationStatus = LoadingStatus.loading;
    _mutationErrorMessage = null;
    notifyListeners();

    try {
      final created = await _appointmentRepository
          .bookAppointment(
            doctor: doctor,
            dateTime: dateTime,
            patientId: patientId,
            reason: reason,
          )
          .timeout(_requestTimeout);
      _appointments = [
        created,
        ..._appointments.where((item) => item.id != created.id),
      ];
      _mutationStatus = LoadingStatus.success;
      _eventBus?.emit(AppointmentBooked(created.id));
      return true;
    } on ConflictException catch (e) {
      _mutationErrorMessage = _conflictMessage(e);
      _mutationStatus = LoadingStatus.error;
      return false;
    } on TimeoutException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _mutationErrorMessage = e.message;
      _mutationStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _mutationErrorMessage = 'No se pudo registrar el turno en mostrador.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Reschedules or updates an appointment (`PATCH /appointments/:id`),
  /// surfacing HTTP 409 slot/practitioner conflicts cleanly.
  Future<bool> rescheduleAppointment({
    required String appointmentId,
    required String date,
    required String startTime,
    String? endTime,
    required String practitionerId,
    required String office,
    String? specialty,
  }) async {
    if (_mutationStatus == LoadingStatus.loading) return false;
    _mutationStatus = LoadingStatus.loading;
    _mutationErrorMessage = null;
    notifyListeners();

    try {
      final updated = await _appointmentRepository
          .rescheduleAppointment(
            appointmentId: appointmentId,
            date: date,
            startTime: startTime,
            endTime: endTime,
            practitionerId: practitionerId,
            office: office,
            specialty: specialty,
          )
          .timeout(_requestTimeout);

      final matchedDoctor = _doctors
          .where((doc) => doc.id == practitionerId)
          .firstOrNull;
      final normalized = (updated.doctor.name.isEmpty && matchedDoctor != null)
          ? updated.copyWith(doctor: matchedDoctor)
          : updated;

      final exists = _appointments.any((a) => a.id == appointmentId);
      _appointments = exists
          ? _appointments
                .map((a) => a.id == appointmentId ? normalized : a)
                .toList()
          : [normalized, ..._appointments];
      _mutationStatus = LoadingStatus.success;
      _eventBus?.emit(AppointmentBooked(normalized.id));
      return true;
    } on ConflictException catch (e) {
      _mutationErrorMessage = _conflictMessage(e);
      _mutationStatus = LoadingStatus.error;
      return false;
    } on TimeoutException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _mutationErrorMessage = e.message;
      _mutationStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _mutationErrorMessage = 'No se pudo reprogramar el turno.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Performs an administrative cancellation (`PATCH /appointments/:id/cancel`).
  Future<bool> cancelAppointment(String appointmentId) async {
    if (_mutationStatus == LoadingStatus.loading) return false;
    _mutationStatus = LoadingStatus.loading;
    _mutationErrorMessage = null;
    notifyListeners();

    try {
      final cancelled = await _appointmentRepository
          .cancelAppointment(appointmentId)
          .timeout(_requestTimeout);
      _appointments = _appointments
          .map((a) => a.id == appointmentId ? cancelled : a)
          .toList();
      _mutationStatus = LoadingStatus.success;
      _eventBus?.emit(AppointmentCancelled(appointmentId));
      return true;
    } on TimeoutException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _mutationErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _mutationErrorMessage = e.message;
      _mutationStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _mutationErrorMessage = 'No se pudo cancelar el turno.';
      _mutationStatus = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  String _conflictMessage(ConflictException e) {
    final msg = e.message.trim();
    if (msg.isEmpty ||
        msg == 'The requested operation conflicts with existing data.') {
      return 'Conflicto de agenda (409): el profesional o consultorio ya tiene un turno asignado en ese horario.';
    }
    return msg;
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    stopRealtimeMonitoring();
    super.dispose();
  }
}
