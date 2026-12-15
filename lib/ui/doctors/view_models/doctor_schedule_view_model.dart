import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/doctor.dart';
import '../../../domain/models/doctor_schedule.dart';
import '../../core/enums/loading_status.dart';

enum ScheduleViewMode { grid, weeklyCalendar }

class DoctorScheduleViewModel extends ChangeNotifier {
  DoctorScheduleViewModel({
    required AppointmentRepository repository,
    ClinicalEventBus? eventBus,
    Duration requestTimeout = const Duration(seconds: 10),
  }) : _repository = repository,
       _eventBus = eventBus,
       _requestTimeout = requestTimeout {
    _appointmentCancelledSub = _eventBus?.on<AppointmentCancelled>().listen((
      _,
    ) {
      load();
    });
    _appointmentBookedSub = _eventBus?.on<AppointmentBooked>().listen((_) {
      load();
    });
  }

  final AppointmentRepository _repository;
  final ClinicalEventBus? _eventBus;
  final Duration _requestTimeout;
  StreamSubscription<AppointmentCancelled>? _appointmentCancelledSub;
  StreamSubscription<AppointmentBooked>? _appointmentBookedSub;

  LoadingStatus _status = LoadingStatus.initial;
  LoadingStatus get status => _status;

  bool _isSaving = false;
  bool get isSaving => _isSaving;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  List<Doctor> _doctors = [];
  List<Doctor> get doctors => List.unmodifiable(_doctors);

  List<DoctorSchedule> _schedules = [];
  List<DoctorSchedule> get schedules => List.unmodifiable(_schedules);

  Doctor? _selectedDoctor;
  Doctor? get selectedDoctor => _selectedDoctor;

  ScheduleViewMode _viewMode = ScheduleViewMode.grid;
  ScheduleViewMode get viewMode => _viewMode;

  List<DoctorSchedule> get filteredSchedules {
    if (_selectedDoctor == null) {
      return _schedules;
    }
    return _schedules.where((s) => s.doctorId == _selectedDoctor!.id).toList();
  }

  List<DoctorSchedule> schedulesForDay(int dayOfWeek) {
    return filteredSchedules.where((s) => s.dayOfWeek == dayOfWeek).toList();
  }

  void selectDoctor(Doctor? doctor) {
    _selectedDoctor = doctor;
    notifyListeners();
  }

  void toggleViewMode(ScheduleViewMode mode) {
    _viewMode = mode;
    notifyListeners();
  }

  Doctor? findDoctorById(String doctorId) {
    return _doctors.where((d) => d.id == doctorId).firstOrNull;
  }

  Future<bool> saveSchedule(DoctorSchedule schedule) async {
    if (_isSaving || _status == LoadingStatus.loading) return false;
    _isSaving = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final savedSchedule = await _repository
          .saveDoctorSchedule(schedule: schedule)
          .timeout(_requestTimeout);
      final index = _schedules.indexWhere(
        (item) => item.id == savedSchedule.id,
      );
      if (index == -1) {
        _schedules = [..._schedules, savedSchedule];
      } else {
        final updated = List<DoctorSchedule>.from(_schedules);
        updated[index] = savedSchedule;
        _schedules = updated;
      }
      _eventBus?.emit(DoctorScheduleUpdated(savedSchedule.doctorId));
      _status = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo guardar la disponibilidad.';
      _status = LoadingStatus.error;
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<void> load() async {
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        _repository.getAvailableDoctors(),
        _repository.getDoctorSchedules(),
      ]).timeout(_requestTimeout);
      _doctors = results[0] as List<Doctor>;
      _schedules = results[1] as List<DoctorSchedule>;
      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudieron cargar las agendas médicas.';
      _status = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _appointmentCancelledSub?.cancel();
    _appointmentBookedSub?.cancel();
    super.dispose();
  }
}
