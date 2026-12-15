import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../core/time/clock.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/doctor.dart';
import '../../../domain/models/time_slot.dart';
import '../../core/enums/loading_status.dart';

class AppointmentViewModel extends ChangeNotifier {
  AppointmentViewModel({
    required AppointmentRepository repository,
    NotificationRepository? notificationRepository,
    DateTime? initialDate,
    ClinicalEventBus? eventBus,
    Clock? clock,
    Duration requestTimeout = const Duration(seconds: 10),
  }) : _repository = repository,
       _eventBus = eventBus,
       _clock = clock ?? Clock.system,
       _requestTimeout = requestTimeout,
       _notificationRepository = notificationRepository {
    final date = initialDate ?? _clock.now().add(const Duration(days: 1));
    _selectedDate = DateTime(date.year, date.month, date.day);
  }

  final AppointmentRepository _repository;
  final NotificationRepository? _notificationRepository;
  final ClinicalEventBus? _eventBus;
  final Clock _clock;
  final Duration _requestTimeout;

  DateTime get initialBaseDate => _selectedDate;

  LoadingStatus _status = LoadingStatus.loading;
  LoadingStatus get status => _status;

  LoadingStatus _bookingStatus = LoadingStatus.initial;
  LoadingStatus get bookingStatus => _bookingStatus;

  String? _bookingErrorMessage;
  String? get bookingErrorMessage => _bookingErrorMessage;

  bool _lastReminderPermissionGranted = true;
  bool get lastReminderPermissionGranted => _lastReminderPermissionGranted;

  List<Doctor> _doctors = [];
  List<Doctor> get doctors => List.unmodifiable(_doctors);

  List<String> _specialties = [];
  List<String> get specialties => List.unmodifiable(_specialties);
  bool get hasCachedData => _doctors.isNotEmpty || _specialties.isNotEmpty;

  String? _selectedSpecialty;
  String? get selectedSpecialty => _selectedSpecialty;

  Doctor? _selectedDoctor;
  Doctor? get selectedDoctor => _selectedDoctor;

  late DateTime _selectedDate;
  DateTime get selectedDate => _selectedDate;

  String _selectedTime = '09:00 HS';
  String get selectedTime => _selectedTime;

  List<TimeSlot> _timeSlots = [];
  List<TimeSlot> get availableSlots => List.unmodifiable(_timeSlots);
  List<TimeSlot> get timeSlots => List.unmodifiable(_timeSlots);

  List<TimeSlot> get morningSlots =>
      List.unmodifiable(_timeSlots.where((s) => s.isMorning));

  List<TimeSlot> get afternoonSlots =>
      List.unmodifiable(_timeSlots.where((s) => s.isAfternoon));

  bool _isLoadingSlots = false;
  bool get isLoadingSlots => _isLoadingSlots;

  TimeSlot? get selectedSlot {
    for (final slot in _timeSlots) {
      if (slot.label == _selectedTime || slot.startTime == _selectedTime) {
        return slot;
      }
    }
    return null;
  }

  String get formattedSelectedDate {
    final day = _selectedDate.day.toString().padLeft(2, '0');
    final month = _selectedDate.month.toString().padLeft(2, '0');
    final year = _selectedDate.year.toString();
    return '$day / $month / $year';
  }

  String get isoSelectedDate {
    final day = _selectedDate.day.toString().padLeft(2, '0');
    final month = _selectedDate.month.toString().padLeft(2, '0');
    final year = _selectedDate.year.toString();
    return '$year-$month-$day';
  }

  /// Returns the reactive list of doctors filtered by the currently selected specialty.
  List<Doctor> get filteredDoctors {
    final activeDocs = _doctors.where((d) => d.isActive).toList();
    final specialty = _selectedSpecialty;
    if (specialty == null || specialty.isEmpty || specialty == 'Todas') {
      return List.unmodifiable(activeDocs);
    }
    return List.unmodifiable(
      activeDocs.where((d) => d.allSpecialties.contains(specialty)),
    );
  }

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  Future<void> load() async {
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();

    try {
      try {
        _specialties = await _repository.getSpecialties().timeout(
          _requestTimeout,
        );
      } catch (_) {
        _specialties = [];
      }

      _doctors = await _repository.getAvailableDoctors().timeout(
        _requestTimeout,
      );

      if (_specialties.isEmpty) {
        _specialties = _doctors
            .expand((d) => d.allSpecialties)
            .toSet()
            .toList();
      }

      final available = filteredDoctors;
      if (available.isNotEmpty && _selectedDoctor == null) {
        _selectedDoctor = available.first;
      }
      await _loadSlots();
      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar la disponibilidad médica.';
      _status = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  void selectSpecialty(String? specialty) {
    _selectedSpecialty = specialty;
    final matching = filteredDoctors;
    if (_selectedDoctor == null || !matching.contains(_selectedDoctor)) {
      _selectedDoctor = matching.isNotEmpty ? matching.first : null;
    }
    _loadSlots();
    notifyListeners();
  }

  void selectDoctor(Doctor? doctor) {
    _selectedDoctor = doctor;
    _loadSlots();
    notifyListeners();
  }

  void selectDate(DateTime date) {
    _selectedDate = DateTime(date.year, date.month, date.day);
    _loadSlots();
    notifyListeners();
  }

  void selectTime(String time) {
    _selectedTime = time;
    notifyListeners();
  }

  Future<void> _loadSlots() async {
    final doctor = _selectedDoctor;
    if (doctor == null) {
      _timeSlots = [];
      return;
    }
    _isLoadingSlots = true;
    notifyListeners();

    try {
      _timeSlots = await _repository
          .getAvailableSlots(doctorId: doctor.id, date: isoSelectedDate)
          .timeout(_requestTimeout);
      if (_timeSlots.isNotEmpty &&
          !_timeSlots.any(
            (s) =>
                '${s.startTime} HS' == _selectedTime ||
                s.startTime == _selectedTime,
          )) {
        _selectedTime = '${_timeSlots.first.startTime} HS';
      }
    } on TimeoutException {
      _timeSlots = [];
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
    } on TimeoutNetworkException {
      _timeSlots = [];
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
    } catch (_) {
      _timeSlots = [];
    } finally {
      _isLoadingSlots = false;
      notifyListeners();
    }
  }

  Future<void> loadAvailableSlots() => _loadSlots();

  /// Parses an appointment display string (`21 / 08 / 2026 - 10:30 HS`) to [DateTime].
  DateTime parseAppointmentDateTime(String dateTimeStr) {
    try {
      if (dateTimeStr.contains('-')) {
        final parts = dateTimeStr.split('-');
        final datePart = parts[0].trim();
        final timePart = parts.length > 1 ? parts[1].trim() : '09:00';

        final dateComponents = datePart.split('/');
        if (dateComponents.length == 3) {
          final day = int.parse(dateComponents[0].trim());
          final month = int.parse(dateComponents[1].trim());
          final year = int.parse(dateComponents[2].trim());

          final timeComponents = timePart
              .replaceAll(RegExp(r'[^0-9:]'), '')
              .split(':');
          final hour = timeComponents.isNotEmpty
              ? int.parse(timeComponents[0])
              : 9;
          final minute = timeComponents.length > 1
              ? int.parse(timeComponents[1])
              : 0;

          return DateTime(year, month, day, hour, minute);
        }
      }
    } catch (_) {}
    return _clock.now().add(const Duration(days: 2));
  }

  Future<bool> confirmAppointment({String? reason, String? patientId}) async {
    if (_bookingStatus == LoadingStatus.loading) return false;
    final doctor = _selectedDoctor;
    if (doctor == null) {
      _errorMessage = 'Debe seleccionar un profesional.';
      _bookingStatus = LoadingStatus.error;
      _bookingErrorMessage = null;
      notifyListeners();
      return false;
    }

    _bookingStatus = LoadingStatus.loading;
    _errorMessage = null;
    _bookingErrorMessage = null;
    notifyListeners();

    try {
      final dateTimeStr = '$formattedSelectedDate - $_selectedTime';
      final appointment = await _repository
          .bookAppointment(
            doctor: doctor,
            dateTime: dateTimeStr,
            patientId: patientId,
            reason: reason,
          )
          .timeout(_requestTimeout);

      // Schedule local reminder 24 hours before via NotificationRepository
      try {
        await _notificationRepository?.scheduleReminderForAppointment(
          appointment,
        );
      } catch (_) {}

      _eventBus?.emit(AppointmentBooked(appointment.id));

      await _repository.clearBookingDraft();
      _bookingStatus = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _bookingErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _bookingStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _bookingErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _bookingStatus = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _bookingErrorMessage = e.message;
      _bookingStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo concretar la reserva del turno.';
      _bookingErrorMessage = null;
      _bookingStatus = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  /// Requests notification permission right after confirming a booking when
  /// notifications are not yet enabled, without blocking the booking flow.
  Future<bool> requestReminderPermissionIfNeeded() async {
    final repo = _notificationRepository;
    if (repo == null) {
      _lastReminderPermissionGranted = true;
      return true;
    }
    try {
      final alreadyEnabled = await repo.areNotificationsEnabled();
      if (alreadyEnabled) {
        _lastReminderPermissionGranted = true;
        return true;
      }
      final granted = await repo.requestNotificationPermission();
      _lastReminderPermissionGranted = granted;
      return granted;
    } catch (_) {
      _lastReminderPermissionGranted = false;
      return false;
    } finally {
      notifyListeners();
    }
  }

  Future<void> saveDraft({String? reason}) async {
    try {
      final draft = AppointmentDraft(
        doctorId: _selectedDoctor?.id,
        specialty: _selectedSpecialty,
        selectedDate: formattedSelectedDate,
        selectedTime: _selectedTime,
        reason: reason,
      );
      await _repository.saveBookingDraft(draft);
    } catch (_) {}
  }

  Future<void> loadDraft() async {
    try {
      final draft = await _repository.loadBookingDraft();
      if (draft != null) {
        if (draft.specialty != null) _selectedSpecialty = draft.specialty;
        if (draft.doctorId != null) {
          final matched = _doctors
              .where((d) => d.id == draft.doctorId)
              .firstOrNull;
          if (matched != null) _selectedDoctor = matched;
        }
        if (draft.selectedTime != null) _selectedTime = draft.selectedTime!;
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> clearDraft() async {
    try {
      await _repository.clearBookingDraft();
    } catch (_) {}
  }

  Future<bool> cancelAppointment(String appointmentId) async {
    if (_bookingStatus == LoadingStatus.loading) return false;
    _bookingStatus = LoadingStatus.loading;
    notifyListeners();

    try {
      await _repository
          .cancelAppointment(appointmentId)
          .timeout(_requestTimeout);
      await _notificationRepository?.cancelAppointmentReminder(appointmentId);
      _eventBus?.emit(AppointmentCancelled(appointmentId));
      _bookingStatus = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _bookingErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _bookingStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _bookingErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _bookingStatus = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _bookingErrorMessage = e.message;
      _bookingStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _bookingErrorMessage = null;
      _bookingStatus = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  void resetBookingStatus() {
    _bookingStatus = LoadingStatus.initial;
    _errorMessage = null;
    _bookingErrorMessage = null;
    _lastReminderPermissionGranted = true;
    notifyListeners();
  }

  /// Resets in-memory availability and selection state across sessions.
  void reset() {
    _status = LoadingStatus.loading;
    _bookingStatus = LoadingStatus.initial;
    _errorMessage = null;
    _bookingErrorMessage = null;
    _lastReminderPermissionGranted = true;
    _doctors = [];
    _specialties = [];
    _selectedSpecialty = null;
    _selectedDoctor = null;
    _timeSlots = [];
    _isLoadingSlots = false;
    _selectedTime = '09:00 HS';
    final date = _clock.now().add(const Duration(days: 1));
    _selectedDate = DateTime(date.year, date.month, date.day);
    notifyListeners();
  }
}
