import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../core/platform/app_policies.dart';
import '../../../core/services/clinical_event_bus.dart';
import '../../../core/utils/sync_time_formatter.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../data/repositories/patient_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/doctor.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';

/// Operational state and summary for the administrative portal.
class AdminHomeViewModel extends ChangeNotifier {
  AdminHomeViewModel({
    required PatientRepository patientRepository,
    required AppointmentRepository appointmentRepository,
    AppPolicies policies = const AppPolicies(),
    AppCapabilities? capabilities,
    ClinicalEventBus? eventBus,
  }) : _patientRepository = patientRepository,
       _appointmentRepository = appointmentRepository,
       _policies = policies,
       _capabilities = capabilities,
       _eventBus = eventBus {
    _eventSub = _eventBus?.on<ClinicalEvent>().listen((event) {
      switch (event) {
        case AppointmentCancelled() ||
            AppointmentBooked() ||
            PatientRegistered() ||
            ClinicalEncounterCreated() ||
            ExternalSyncRequested():
          load(forceRefresh: true);
        case SessionExpired() ||
            DoctorScheduleUpdated() ||
            MedicalRecordUpdated():
          break;
      }
    });
  }

  final PatientRepository _patientRepository;
  final AppointmentRepository _appointmentRepository;
  final AppPolicies _policies;
  final AppCapabilities? _capabilities;
  final ClinicalEventBus? _eventBus;
  StreamSubscription<ClinicalEvent>? _eventSub;
  StreamSubscription<bool>? _connectivitySub;

  bool _hasNetworkConnectivity = true;
  bool get hasNetworkConnectivity => _hasNetworkConnectivity;

  bool get hasCachedData =>
      _patients.isNotEmpty || _appointments.isNotEmpty || _doctors.isNotEmpty;

  bool get shouldShowOfflineBanner => _policies.shouldShowOfflineBanner(
    hasNetworkConnectivity: _hasNetworkConnectivity,
    hasCachedData:
        _patients.isNotEmpty || _appointments.isNotEmpty || _doctors.isNotEmpty,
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
        if (wasOffline && isConnected) {
          load(forceRefresh: true);
        }
      }
    });
  }

  void stopConnectivityMonitoring() {
    _connectivitySub?.cancel();
    _connectivitySub = null;
  }

  LoadingStatus _status = LoadingStatus.initial;
  LoadingStatus get status => _status;

  List<Patient> _patients = [];
  List<Patient> get patients => List.unmodifiable(_patients);

  List<Doctor> _doctors = [];
  List<Doctor> get doctors => List.unmodifiable(_doctors);

  List<Appointment> _appointments = [];
  List<Appointment> get appointments => List.unmodifiable(_appointments);

  int get activeDoctorsCount =>
      _doctors.where((doctor) => doctor.isActive).length;

  int get pendingAppointmentsCount => _appointments
      .where(
        (appointment) =>
            appointment.status == AppointmentStatus.booked &&
            appointment.isUpcoming,
      )
      .length;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  DateTime? _lastSyncTime;
  DateTime? get lastSyncTime => _lastSyncTime;

  String? _lastSyncFormatted;
  String? get lastSyncFormatted => _lastSyncFormatted;

  Future<void> load({bool forceRefresh = false}) async {
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait<Object>([
        _patientRepository.getPatients(forceRefresh: forceRefresh),
        _appointmentRepository.getAvailableDoctors(),
        _appointmentRepository.getScheduledAppointments(),
      ]);
      _patients = results[0] as List<Patient>;
      _doctors = results[1] as List<Doctor>;
      _appointments = results[2] as List<Appointment>;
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
      _errorMessage = 'No se pudo cargar el resumen operativo.';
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

  @override
  void dispose() {
    _eventSub?.cancel();
    stopConnectivityMonitoring();
    super.dispose();
  }
}
