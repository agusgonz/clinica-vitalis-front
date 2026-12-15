import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../core/platform/app_policies.dart';
import '../../../core/services/clinical_event_bus.dart';
import '../../../core/time/clock.dart';
import '../../../core/utils/sync_time_formatter.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../data/repositories/patient_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';

enum HealthAppointmentStatus {
  cited,
  waiting,
  inConsultation,
  attended,
  cancelled,
}

enum HealthStaffAgendaViewMode { dailyWorklist, hourlyGrid, weeklyCalendar }

enum HealthStaffPatientsScope { withAppointments, allDirectory }

/// Coordinates the practitioner's assigned schedule, calendar views, and mutations.
class HealthStaffHomeViewModel extends ChangeNotifier {
  HealthStaffHomeViewModel({
    required AppointmentRepository appointmentRepository,
    required PatientRepository patientRepository,
    AppPolicies policies = const AppPolicies(),
    AppCapabilities? capabilities,
    ClinicalEventBus? eventBus,
    Clock clock = Clock.system,
  }) : _appointmentRepository = appointmentRepository,
       _patientRepository = patientRepository,
       _policies = policies,
       _capabilities = capabilities,
       _eventBus = eventBus,
       _clock = clock {
    final now = _clock.now();
    final today = DateTime(now.year, now.month, now.day);
    _selectedDate = today;
    _weekStart = today.subtract(Duration(days: today.weekday - 1));
    _eventSub = _eventBus?.on<ClinicalEvent>().listen((event) {
      switch (event) {
        case AppointmentCancelled(:final appointmentId):
          if (_pendingSelfCancelledIds.remove(appointmentId)) break;
          if (_doctorId.isNotEmpty) {
            load(doctorId: _doctorId, forceRefresh: true);
          }
        case AppointmentBooked() ||
            ClinicalEncounterCreated() ||
            ExternalSyncRequested():
          if (_doctorId.isNotEmpty) {
            load(doctorId: _doctorId, forceRefresh: true);
          }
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
  final AppPolicies _policies;
  final AppCapabilities? _capabilities;
  final ClinicalEventBus? _eventBus;
  final Clock _clock;

  bool _hasNetworkConnectivity = true;
  bool get hasNetworkConnectivity => _hasNetworkConnectivity;

  bool get hasCachedData => _appointments.isNotEmpty || _patients.isNotEmpty;

  bool get shouldShowOfflineBanner => _policies.shouldShowOfflineBanner(
    hasNetworkConnectivity: _hasNetworkConnectivity,
    hasCachedData: _appointments.isNotEmpty || _patients.isNotEmpty,
  );

  void startConnectivityMonitoring() {
    final capabilities = _capabilities;
    if (capabilities == null || _connectivitySub != null) return;
    _connectivitySub = capabilities.hasNetworkConnectivity.listen((
      isConnected,
    ) {
      if (_hasNetworkConnectivity != isConnected) {
        final wasOffline = !_hasNetworkConnectivity;
        _hasNetworkConnectivity = isConnected;
        notifyListeners();
        if (wasOffline && isConnected && _doctorId.isNotEmpty) {
          load(doctorId: _doctorId, forceRefresh: true);
        }
      }
    });
  }

  void stopConnectivityMonitoring() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  StreamSubscription<ClinicalEvent>? _eventSub;
  StreamSubscription<List<Appointment>>? _appointmentsSubscription;
  StreamSubscription<bool>? _connectivitySub;

  LoadingStatus _status = LoadingStatus.initial;
  LoadingStatus get status => _status;
  LoadingStatus _mutationStatus = LoadingStatus.initial;
  LoadingStatus get mutationStatus => _mutationStatus;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;
  String? _mutationErrorMessage;
  String? get mutationErrorMessage => _mutationErrorMessage;
  DateTime? _lastSyncTime;
  DateTime? get lastSyncTime => _lastSyncTime;
  String? _lastSyncFormatted;
  String? get lastSyncFormatted => _lastSyncFormatted;
  String _doctorId = '';
  bool _appointmentsAccessRestricted = false;
  final Set<String> _pendingSelfCancelledIds = {};
  List<Appointment> _appointments = [];
  List<Patient> _patients = [];
  final Map<String, HealthAppointmentStatus> _statusByAppointment = {};
  HealthAppointmentStatus? _selectedStatus;
  AppointmentStatus? _selectedAppointmentStatus;
  HealthStaffAgendaViewMode _viewMode = HealthStaffAgendaViewMode.dailyWorklist;
  HealthStaffPatientsScope _patientsScope =
      HealthStaffPatientsScope.withAppointments;
  DateTime? _selectedDate;
  late DateTime _weekStart;
  String _patientQuery = '';
  String _directorySearchQuery = '';
  List<Patient>? _directorySearchResults;
  bool _isSearchingDirectory = false;

  bool get appointmentsAccessRestricted => _appointmentsAccessRestricted;
  List<Appointment> get appointments => List.unmodifiable(_appointments);
  List<Patient> get patients => List.unmodifiable(_patients);
  HealthStaffPatientsScope get patientsScope => _patientsScope;
  bool get isSearchingDirectory => _isSearchingDirectory;
  List<Patient> get directoryPatients =>
      List.unmodifiable(_directorySearchResults ?? _patients);
  HealthAppointmentStatus? get selectedStatus => _selectedStatus;
  AppointmentStatus? get selectedAppointmentStatus =>
      _selectedAppointmentStatus;
  HealthStaffAgendaViewMode get viewMode => _viewMode;
  DateTime? get selectedDate => _selectedDate;
  DateTime get weekStart => _weekStart;
  String get patientQuery => _patientQuery;
  bool get isTodaySelected {
    final date = _selectedDate;
    if (date == null) return false;
    final now = _clock.now();
    return date.year == now.year &&
        date.month == now.month &&
        date.day == now.day;
  }

  List<DateTime> get weekDays => List.unmodifiable(
    List.generate(7, (index) => _weekStart.add(Duration(days: index))),
  );
  bool get hasActiveFilters =>
      _selectedDate != null ||
      _patientQuery.trim().isNotEmpty ||
      _selectedStatus != null ||
      _selectedAppointmentStatus != null;

  List<Appointment> get _appointmentsMatchingNonDateFilters {
    final query = _patientQuery.trim().toLowerCase();
    final filtered = _appointments.where((appointment) {
      if (_selectedAppointmentStatus != null &&
          backendStatusFor(appointment) != _selectedAppointmentStatus) {
        return false;
      }
      if (_selectedStatus != null &&
          statusFor(appointment) != _selectedStatus) {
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

  String _officeLabelFor(Appointment appointment) {
    final office = appointment.office.trim();
    if (office.isNotEmpty) return office;
    final branch = appointment.branch.trim();
    return branch.isNotEmpty ? branch : 'Consultorio';
  }

  List<String> get gridOfficeColumns {
    final offices = <String>{};
    for (final appointment in filteredAppointments) {
      offices.add(_officeLabelFor(appointment));
    }
    final sorted = offices.toList()..sort();
    return List.unmodifiable(sorted);
  }

  List<String> get gridTimeRows {
    final times = <String>{};
    for (final appointment in filteredAppointments) {
      times.add(formatTimeLabel(appointment));
    }
    final sorted = times.toList()..sort();
    return List.unmodifiable(sorted);
  }

  List<Appointment> appointmentsForCell(String timeRow, String officeColumn) {
    return List.unmodifiable(
      filteredAppointments.where(
        (appointment) =>
            _officeLabelFor(appointment) == officeColumn &&
            formatTimeLabel(appointment) == timeRow,
      ),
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
      final clean = parts.last.replaceAll(RegExp(r'(HS|hs|h|H)'), '').trim();
      if (clean.isNotEmpty) return clean;
    }
    return appointment.dateTime;
  }

  List<Patient> get patientsWithAppointments {
    final patientIds = _appointments
        .map((appointment) => appointment.patientId)
        .toSet();
    return _patients
        .where((patient) => patientIds.contains(patient.id))
        .toList(growable: false);
  }

  List<Appointment> get dateScopedAppointments {
    final dateFilter = _selectedDate;
    if (dateFilter == null) return List.unmodifiable(_appointments);
    return List.unmodifiable(
      _appointments.where((appointment) {
        final dt = appointment.scheduledDateTime;
        if (dt == null) return false;
        return dt.year == dateFilter.year &&
            dt.month == dateFilter.month &&
            dt.day == dateFilter.day;
      }),
    );
  }

  int get scopedTotalCount => dateScopedAppointments.length;
  int get scopedPendingCount => dateScopedAppointments.where((appointment) {
    final status = statusFor(appointment);
    return status == HealthAppointmentStatus.cited ||
        status == HealthAppointmentStatus.waiting ||
        status == HealthAppointmentStatus.inConsultation;
  }).length;
  int get scopedAttendedCount => dateScopedAppointments
      .where(
        (appointment) =>
            statusFor(appointment) == HealthAppointmentStatus.attended,
      )
      .length;

  /// Returns the highest-priority active appointment from [filteredAppointments]
  /// for the "Siguiente en agenda" quick-start card.
  Appointment? get nextBookedAppointment {
    final candidates = filteredAppointments
        .where(
          (appointment) =>
              backendStatusFor(appointment) == AppointmentStatus.booked,
        )
        .toList(growable: false);
    if (candidates.isEmpty) return null;
    for (final priority in const [
      HealthAppointmentStatus.inConsultation,
      HealthAppointmentStatus.waiting,
      HealthAppointmentStatus.cited,
    ]) {
      final hit = candidates
          .where((appointment) => statusFor(appointment) == priority)
          .firstOrNull;
      if (hit != null) return hit;
    }
    return candidates.first;
  }

  int get appointmentsTodayCount => _appointments.length;
  int get waitingCount => _appointments.where((appointment) {
    final status = statusFor(appointment);
    return status == HealthAppointmentStatus.cited ||
        status == HealthAppointmentStatus.waiting;
  }).length;
  int get citedCount => waitingCount;
  int get inConsultationCount => _appointments
      .where(
        (appointment) =>
            statusFor(appointment) == HealthAppointmentStatus.inConsultation,
      )
      .length;
  int get attendedCount => _appointments
      .where(
        (appointment) =>
            statusFor(appointment) == HealthAppointmentStatus.attended,
      )
      .length;

  HealthAppointmentStatus statusFor(Appointment appointment) =>
      _statusByAppointment[appointment.id] ??
      switch (appointment.status) {
        AppointmentStatus.booked => HealthAppointmentStatus.cited,
        AppointmentStatus.attended => HealthAppointmentStatus.attended,
        AppointmentStatus.cancelled => HealthAppointmentStatus.cancelled,
      };

  /// Maps local session state back to the Swagger backend status (`booked`, `cancelled`, `attended`).
  AppointmentStatus backendStatusFor(Appointment appointment) {
    final localStatus = statusFor(appointment);
    return switch (localStatus) {
      HealthAppointmentStatus.cited ||
      HealthAppointmentStatus.waiting ||
      HealthAppointmentStatus.inConsultation => AppointmentStatus.booked,
      HealthAppointmentStatus.attended => AppointmentStatus.attended,
      HealthAppointmentStatus.cancelled => AppointmentStatus.cancelled,
    };
  }

  Patient? patientFor(Appointment appointment) => _patients
      .where((patient) => patient.id == appointment.patientId)
      .firstOrNull;

  void setViewMode(HealthStaffAgendaViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    notifyListeners();
  }

  void setDateFilter(DateTime? date) {
    _selectedDate = date == null
        ? null
        : DateTime(date.year, date.month, date.day);
    if (_selectedDate != null) {
      _weekStart = _selectedDate!.subtract(
        Duration(days: _selectedDate!.weekday - 1),
      );
    }
    notifyListeners();
  }

  void selectToday() {
    final now = _clock.now();
    setDateFilter(DateTime(now.year, now.month, now.day));
  }

  void shiftSelectedDate(int deltaDays) {
    final base =
        _selectedDate ??
        DateTime(_clock.now().year, _clock.now().month, _clock.now().day);
    setDateFilter(base.add(Duration(days: deltaDays)));
  }

  void shiftWeek(int deltaWeeks) {
    _weekStart = _weekStart.add(Duration(days: deltaWeeks * 7));
    notifyListeners();
  }

  void setPatientQuery(String query) {
    _patientQuery = query;
    notifyListeners();
  }

  void clearFilters() {
    _selectedDate = null;
    _patientQuery = '';
    _selectedStatus = null;
    _selectedAppointmentStatus = null;
    notifyListeners();
  }

  void filterByStatus(HealthAppointmentStatus? status) {
    _selectedStatus = status;
    _selectedAppointmentStatus = null;
    notifyListeners();
  }

  /// Filters appointments by the Swagger backend status (`booked`, `cancelled`, `attended`).
  void filterByAppointmentStatus(AppointmentStatus? status) {
    _selectedAppointmentStatus = status;
    _selectedStatus = null;
    notifyListeners();
  }

  void updateAppointmentStatus(
    Appointment appointment,
    HealthAppointmentStatus status,
  ) {
    _statusByAppointment[appointment.id] = status;
    notifyListeners();
  }

  void setPatientsScope(HealthStaffPatientsScope scope) {
    if (_patientsScope == scope) return;
    _patientsScope = scope;
    notifyListeners();
  }

  /// Queries `GET /patients?search=...` for walk-in lookup across the clinic
  /// directory, gracefully preserving local loaded patients on error.
  Future<void> searchDirectoryPatients(String query) async {
    final trimmed = query.trim();
    _directorySearchQuery = trimmed;
    if (trimmed.isEmpty) {
      _directorySearchResults = null;
      _isSearchingDirectory = false;
      notifyListeners();
      return;
    }

    _isSearchingDirectory = true;
    notifyListeners();
    try {
      final results = await _patientRepository.searchPatients(trimmed);
      if (_directorySearchQuery == trimmed) {
        _directorySearchResults = results;
      }
    } catch (_) {
      // Keep filtering over already loaded patients when remote search fails or is unstubbed.
    } finally {
      if (_directorySearchQuery == trimmed) {
        _isSearchingDirectory = false;
        notifyListeners();
      }
    }
  }

  /// Cancels an appointment on the backend (`PATCH /appointments/:id/cancel`),
  /// which triggers push notification delivery to the patient.
  Future<bool> cancelAppointment(
    String appointmentId, {
    String? cancellationReason,
  }) async {
    if (_mutationStatus == LoadingStatus.loading) return false;
    _mutationStatus = LoadingStatus.loading;
    _mutationErrorMessage = null;
    notifyListeners();

    try {
      final cancelled = await _appointmentRepository.cancelAppointment(
        appointmentId,
        cancellationReason: cancellationReason,
      );
      _appointments = _appointments
          .map((item) => item.id == appointmentId ? cancelled : item)
          .toList(growable: false);
      _statusByAppointment[appointmentId] = HealthAppointmentStatus.cancelled;
      _mutationStatus = LoadingStatus.success;

      if (_eventBus != null) {
        _pendingSelfCancelledIds.add(appointmentId);
        _eventBus.emit(AppointmentCancelled(appointmentId));
      }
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

  void _syncLocalStatusOverrides(List<Appointment> incoming) {
    for (final appointment in incoming) {
      if (appointment.status != AppointmentStatus.booked) {
        _statusByAppointment.remove(appointment.id);
      }
    }
  }

  Future<void> load({
    required String doctorId,
    bool forceRefresh = false,
  }) async {
    _doctorId = doctorId;
    _status = LoadingStatus.loading;
    _errorMessage = null;
    _appointmentsAccessRestricted = false;
    notifyListeners();
    try {
      Future<List<Appointment>> fetchAppointments() async {
        try {
          return await _appointmentRepository.getScheduledAppointments();
        } catch (error) {
          if (_isForbiddenError(error)) {
            _appointmentsAccessRestricted = true;
            return const [];
          }
          rethrow;
        }
      }

      final results = await Future.wait([
        fetchAppointments(),
        _patientRepository.getPatients(forceRefresh: forceRefresh),
      ]);
      final allAppointments = results[0] as List<Appointment>;
      _appointments = allAppointments
          .where((appointment) => appointment.doctor.id == _doctorId)
          .toList(growable: false);
      _syncLocalStatusOverrides(_appointments);
      _patients = results[1] as List<Patient>;
      _lastSyncTime =
          await _appointmentRepository.getLastSyncTime() ?? DateTime.now();
      _lastSyncFormatted = SyncTimeFormatter.format(_lastSyncTime!);
      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar la agenda del profesional.';
      _status = LoadingStatus.error;
    } finally {
      if (_lastSyncTime == null) {
        _lastSyncTime = await _appointmentRepository.getLastSyncTime();
        if (_lastSyncTime != null) {
          _lastSyncFormatted = SyncTimeFormatter.format(_lastSyncTime!);
        }
      }
      notifyListeners();
    }
  }

  /// Starts real-time reactive schedule synchronization via the appointments stream.
  void startWatchingAppointments({
    Duration pollInterval = const Duration(seconds: 10),
  }) {
    _appointmentsSubscription?.cancel();
    if (_appointmentsAccessRestricted) return;
    _appointmentsSubscription = _appointmentRepository
        .watchScheduledAppointments(pollInterval: pollInterval)
        .listen(
          (updatedAppointments) {
            if (_doctorId.isEmpty) return;
            _appointmentsAccessRestricted = false;
            _appointments = updatedAppointments
                .where((appointment) => appointment.doctor.id == _doctorId)
                .toList(growable: false);
            _syncLocalStatusOverrides(_appointments);
            notifyListeners();
          },
          onError: (Object error) {
            if (_isForbiddenError(error)) {
              _appointmentsAccessRestricted = true;
              stopWatchingAppointments();
              notifyListeners();
            }
          },
        );
  }

  bool _isForbiddenError(Object error) => error is ForbiddenException;

  /// Stops reactive monitoring of the medical schedule.
  void stopWatchingAppointments() {
    _appointmentsSubscription?.cancel();
    _appointmentsSubscription = null;
  }

  @override
  void dispose() {
    _eventSub?.cancel();
    stopWatchingAppointments();
    stopConnectivityMonitoring();
    super.dispose();
  }
}
