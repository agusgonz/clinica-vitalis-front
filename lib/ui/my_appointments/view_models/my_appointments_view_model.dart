import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../core/utils/sync_time_formatter.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/appointment.dart';
import '../../core/enums/loading_status.dart';

class MyAppointmentsViewModel extends ChangeNotifier {
  MyAppointmentsViewModel({
    required AppointmentRepository repository,
    NotificationRepository? notificationRepository,
    ClinicalEventBus? eventBus,
  }) : _repository = repository,
       _notificationRepository = notificationRepository,
       _eventBus = eventBus {
    _bookedSub = _eventBus?.on<AppointmentBooked>().listen((_) {
      load(forceRefresh: true, silent: hasCachedData);
    });
    _cancelledSub = _eventBus?.on<AppointmentCancelled>().listen((_) {
      load(forceRefresh: true, silent: hasCachedData);
    });
    _syncSub = _eventBus?.on<ExternalSyncRequested>().listen((_) {
      load(forceRefresh: true, silent: hasCachedData);
    });
  }

  final AppointmentRepository _repository;
  final NotificationRepository? _notificationRepository;
  final ClinicalEventBus? _eventBus;
  StreamSubscription<AppointmentBooked>? _bookedSub;
  StreamSubscription<AppointmentCancelled>? _cancelledSub;
  StreamSubscription<ExternalSyncRequested>? _syncSub;
  bool _isLoading = false;
  bool _disposed = false;

  LoadingStatus _status = LoadingStatus.loading;
  LoadingStatus get status => _status;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  LoadingStatus _actionStatus = LoadingStatus.initial;
  LoadingStatus get actionStatus => _actionStatus;

  List<Appointment> _appointments = [];
  List<Appointment> get appointments => List.unmodifiable(_appointments);
  bool get hasCachedData => _appointments.isNotEmpty;

  List<Appointment> get upcomingAppointments => List.unmodifiable(
    _appointments.where(
      (a) => a.isUpcoming && a.status == AppointmentStatus.booked,
    ),
  );

  List<Appointment> get pastAppointments => List.unmodifiable(
    _appointments.where(
      (a) => !a.isUpcoming || a.status != AppointmentStatus.booked,
    ),
  );

  DateTime? _lastSyncTime;

  /// Raw timestamp of the last successful refresh with the API / encrypted storage.
  DateTime? get lastSyncTime => _lastSyncTime;

  String? _lastSyncFormatted;

  /// Formatted synchronization timestamp:
  /// `"Última sincronización: DD/MM/AAAA a las HH:MM hs"`.
  String? get lastSyncFormatted => _lastSyncFormatted;

  Future<void> load({bool forceRefresh = false, bool silent = false}) async {
    if (silent && _isLoading) return;
    _isLoading = true;
    final keepExistingContent = silent && hasCachedData;
    if (!keepExistingContent) {
      _status = LoadingStatus.loading;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      _appointments = await _repository.getScheduledAppointments(
        forceRefresh: forceRefresh,
      );
      _lastSyncTime = await _repository.getLastSyncTime();
      if (_lastSyncTime != null) {
        _lastSyncFormatted = SyncTimeFormatter.format(_lastSyncTime!);
      }
      _status = LoadingStatus.success;
      _errorMessage = null;
    } on TimeoutException {
      if (!keepExistingContent) {
        _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
        _status = LoadingStatus.error;
      }
    } on TimeoutNetworkException {
      if (!keepExistingContent) {
        _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
        _status = LoadingStatus.error;
      }
    } catch (_) {
      if (!keepExistingContent) {
        _errorMessage = 'No se pudieron cargar tus turnos.';
        _status = LoadingStatus.error;
      }
    } finally {
      _isLoading = false;
      if (_lastSyncTime == null) {
        _lastSyncTime = await _repository.getLastSyncTime();
        if (_lastSyncTime != null) {
          _lastSyncFormatted = SyncTimeFormatter.format(_lastSyncTime!);
        }
      }
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  Future<bool> cancelAppointment(String appointmentId) async {
    if (_actionStatus == LoadingStatus.loading) return false;
    _actionStatus = LoadingStatus.loading;
    notifyListeners();

    try {
      await _repository.cancelAppointment(appointmentId);
      await _notificationRepository?.cancelAppointmentReminder(appointmentId);
      _appointments = await _repository.getScheduledAppointments();
      _eventBus?.emit(AppointmentCancelled(appointmentId));
      _actionStatus = LoadingStatus.success;
      return true;
    } catch (_) {
      _actionStatus = LoadingStatus.error;
      return false;
    } finally {
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _bookedSub?.cancel();
    _cancelledSub?.cancel();
    _syncSub?.cancel();
    super.dispose();
  }
}
