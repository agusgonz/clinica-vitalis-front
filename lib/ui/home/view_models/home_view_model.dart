import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/platform/app_capabilities.dart';
import '../../../core/platform/app_policies.dart';
import '../../../core/services/clinical_event_bus.dart';
import '../../../core/utils/sync_time_formatter.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/appointment_repository.dart';
import '../../../data/repositories/medical_history_repository.dart';
import '../../../data/repositories/medical_problem_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/repositories/patient_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/app_notification.dart';
import '../../../domain/models/appointment.dart';
import '../../../domain/models/clinical_encounter.dart';
import '../../../domain/models/medical_problem.dart';
import '../../../domain/models/patient.dart';
import '../../core/enums/loading_status.dart';

class HomeViewModel extends ChangeNotifier {
  HomeViewModel({
    required PatientRepository patientRepository,
    required NotificationRepository notificationRepository,
    required AppointmentRepository appointmentRepository,
    required MedicalHistoryRepository medicalHistoryRepository,
    required MedicalProblemRepository medicalProblemRepository,
    AppCapabilities? capabilities,
    AppPolicies policies = const AppPolicies(),
    ClinicalEventBus? eventBus,
    Duration requestTimeout = const Duration(seconds: 10),
  }) : _capabilities = capabilities,
       _policies = policies,
       _patientRepository = patientRepository,
       _notificationRepository = notificationRepository,
       _appointmentRepository = appointmentRepository,
       _medicalHistoryRepository = medicalHistoryRepository,
       _medicalProblemRepository = medicalProblemRepository,
       _eventBus = eventBus,
       _requestTimeout = requestTimeout {
    _clinicalEventsSub = _eventBus?.on<ClinicalEvent>().listen((event) {
      switch (event) {
        case AppointmentBooked() ||
            ClinicalEncounterCreated() ||
            MedicalRecordUpdated() ||
            ExternalSyncRequested():
          load(forceRefresh: true, silent: hasCachedData);
        case AppointmentCancelled():
          if (!_isHandlingOwnAppointmentMutation) {
            load(forceRefresh: true, silent: hasCachedData);
          }
        case SessionExpired() || PatientRegistered() || DoctorScheduleUpdated():
          break;
      }
    });
  }

  final PatientRepository _patientRepository;
  final NotificationRepository _notificationRepository;
  final AppointmentRepository _appointmentRepository;
  final MedicalHistoryRepository _medicalHistoryRepository;
  final MedicalProblemRepository _medicalProblemRepository;
  final AppCapabilities? _capabilities;
  final AppPolicies _policies;
  StreamSubscription<bool>? _connectivitySubscription;
  final ClinicalEventBus? _eventBus;
  StreamSubscription<ClinicalEvent>? _clinicalEventsSub;
  final Duration _requestTimeout;
  Timer? _realtimeSyncTimer;
  bool _isRefreshing = false;
  bool _disposed = false;

  bool _hasNetworkConnectivity = true;
  bool get hasNetworkConnectivity => _hasNetworkConnectivity;

  bool get shouldShowOfflineBanner => _policies.shouldShowOfflineBanner(
    hasNetworkConnectivity: _hasNetworkConnectivity,
    hasCachedData: _hasCachedData,
  );

  bool get hasCachedData => _hasCachedData;

  bool get _hasCachedData =>
      _patient != null ||
      _notifications.isNotEmpty ||
      _upcomingAppointment != null ||
      _latestEncounter != null ||
      _medicalProblems.isNotEmpty;

  void startConnectivityMonitoring() {
    final capabilities = _capabilities;
    if (capabilities == null || _connectivitySubscription != null) return;

    var receivedConnectivityEvent = false;
    _connectivitySubscription = capabilities.hasNetworkConnectivity.listen((
      isConnected,
    ) {
      receivedConnectivityEvent = true;
      if (_hasNetworkConnectivity == isConnected) return;
      final wasOffline = !_hasNetworkConnectivity;
      _hasNetworkConnectivity = isConnected;
      notifyListeners();

      if (wasOffline && isConnected) {
        load(forceRefresh: true, silent: hasCachedData);
      }
    }, onError: (Object _) {});
    capabilities.isNetworkConnectivityAvailable
        .then((isConnected) {
          if (_connectivitySubscription == null ||
              receivedConnectivityEvent ||
              _hasNetworkConnectivity == isConnected) {
            return;
          }
          final wasOffline = !_hasNetworkConnectivity;
          _hasNetworkConnectivity = isConnected;
          notifyListeners();
          if (wasOffline && isConnected) {
            load(forceRefresh: true, silent: hasCachedData);
          }
        })
        .catchError((Object _) {});
  }

  void stopConnectivityMonitoring() {
    _connectivitySubscription?.cancel();
    _connectivitySubscription = null;
  }

  /// Starts periodic foreground synchronization so external changes made by
  /// health staff or administrative users appear automatically in the UI.
  void startRealtimeSync({
    Duration pollInterval = const Duration(seconds: 20),
  }) {
    _realtimeSyncTimer?.cancel();
    _realtimeSyncTimer = Timer.periodic(pollInterval, (_) {
      if (_disposed || !_hasNetworkConnectivity) return;
      unawaited(load(forceRefresh: true, silent: hasCachedData));
    });
  }

  /// Stops periodic foreground synchronization.
  void stopRealtimeSync() {
    _realtimeSyncTimer?.cancel();
    _realtimeSyncTimer = null;
  }

  LoadingStatus _status = LoadingStatus.loading;
  LoadingStatus get status => _status;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  LoadingStatus _appointmentActionStatus = LoadingStatus.initial;
  LoadingStatus get appointmentActionStatus => _appointmentActionStatus;
  bool _isHandlingOwnAppointmentMutation = false;

  Patient? _patient;
  Patient? get patient => _patient;

  List<AppNotification> _notifications = [];
  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  int get unreadNotificationsCount =>
      _notifications.where((n) => !n.isRead).length;

  int get unreadCount => unreadNotificationsCount;

  Appointment? _upcomingAppointment;
  Appointment? get upcomingAppointment => _upcomingAppointment;

  int _activeAppointmentsCount = 0;
  int get activeAppointmentsCount => _activeAppointmentsCount;

  ClinicalEncounter? _latestEncounter;
  ClinicalEncounter? get latestEncounter => _latestEncounter;

  List<MedicalProblem> _medicalProblems = [];
  List<MedicalProblem> get medicalProblems =>
      List.unmodifiable(_medicalProblems);

  DateTime? _lastSyncTime;

  /// Raw timestamp of the last successful refresh with the API / encrypted storage.
  DateTime? get lastSyncTime => _lastSyncTime;

  String? _lastSyncFormatted;

  /// Formatted synchronization timestamp:
  /// `"Última sincronización: DD/MM/AAAA a las HH:MM hs"`.
  String? get lastSyncFormatted => _lastSyncFormatted;

  bool _showNotifications = false;
  bool get showNotifications => _showNotifications;

  void toggleNotifications() {
    _showNotifications = !_showNotifications;
    if (_showNotifications) {
      if (_notifications.any((n) => !n.isRead)) {
        markAllNotificationsAsRead();
        return;
      }
    }
    notifyListeners();
  }

  void hideNotifications() {
    if (_showNotifications) {
      _showNotifications = false;
      notifyListeners();
    }
  }

  void markNotificationAsRead(String id) {
    final index = _notifications.indexWhere((n) => n.id == id);
    if (index != -1 && !_notifications[index].isRead) {
      final old = _notifications[index];
      final updated = AppNotification(
        id: old.id,
        title: old.title,
        message: old.message,
        date: old.date,
        isRead: true,
        type: old.type,
      );
      final updatedList = List<AppNotification>.from(_notifications);
      updatedList[index] = updated;
      _notifications = updatedList;
      notifyListeners();
    }
  }

  void markAllNotificationsAsRead() {
    if (_notifications.any((n) => !n.isRead)) {
      _notifications = _notifications
          .map(
            (n) => AppNotification(
              id: n.id,
              title: n.title,
              message: n.message,
              date: n.date,
              isRead: true,
              type: n.type,
            ),
          )
          .toList();
      notifyListeners();
    }
  }

  Future<void> load({bool forceRefresh = false, bool silent = false}) async {
    if (silent && _isRefreshing) return;
    _isRefreshing = true;
    final shouldRefreshFromNetwork = forceRefresh && _hasNetworkConnectivity;
    final keepExistingContent = silent && hasCachedData;
    if (!keepExistingContent) {
      _status = LoadingStatus.loading;
      _errorMessage = null;
      notifyListeners();
    }
    try {
      final results = await Future.wait([
        shouldRefreshFromNetwork
            ? _patientRepository.getProfile(forceRefresh: true)
            : _patientRepository.getProfile(),
        shouldRefreshFromNetwork
            ? _notificationRepository.getNotifications(forceRefresh: true)
            : _notificationRepository.getNotifications(),
        shouldRefreshFromNetwork
            ? _appointmentRepository.getScheduledAppointments(
                forceRefresh: true,
              )
            : _appointmentRepository.getScheduledAppointments(),
        _medicalHistoryRepository.getLatestEncounter(
          forceRefresh: shouldRefreshFromNetwork,
        ),
        _medicalProblemRepository.getProblems(
          forceRefresh: shouldRefreshFromNetwork,
        ),
      ]).timeout(_requestTimeout);

      _patient = results[0] as Patient;
      _notifications = results[1] as List<AppNotification>;

      final appointments = results[2] as List<Appointment>;
      final activeAppointments = appointments
          .where((a) => a.isUpcoming && a.status == AppointmentStatus.booked)
          .toList(growable: false);
      _activeAppointmentsCount = activeAppointments.length;
      _upcomingAppointment = activeAppointments.isNotEmpty
          ? activeAppointments.first
          : null;

      _latestEncounter = results[3] as ClinicalEncounter?;
      _medicalProblems = results[4] as List<MedicalProblem>;
      _status = LoadingStatus.success;
      _errorMessage = null;

      _lastSyncTime = await _appointmentRepository.getLastSyncTime();
      if (_lastSyncTime != null) {
        _lastSyncFormatted = SyncTimeFormatter.format(_lastSyncTime!);
      }

      if (!silent) {
        await _notificationRepository.registerDeviceToken();
      }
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
        _errorMessage = 'No se pudo cargar tu resumen clínico.';
        _status = LoadingStatus.error;
      }
    } finally {
      _isRefreshing = false;
      if (_lastSyncTime == null) {
        _lastSyncTime = await _appointmentRepository.getLastSyncTime();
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
    if (_appointmentActionStatus == LoadingStatus.loading) return false;
    _appointmentActionStatus = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();
    _isHandlingOwnAppointmentMutation = true;
    try {
      await _appointmentRepository
          .cancelAppointment(appointmentId)
          .timeout(_requestTimeout);
      await _notificationRepository.cancelAppointmentReminder(appointmentId);
      _eventBus?.emit(AppointmentCancelled(appointmentId));
      _appointmentActionStatus = LoadingStatus.success;
      await load(forceRefresh: true);
      return true;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _appointmentActionStatus = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _appointmentActionStatus = LoadingStatus.error;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo cancelar el turno.';
      _appointmentActionStatus = LoadingStatus.error;
      return false;
    } finally {
      _isHandlingOwnAppointmentMutation = false;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _clinicalEventsSub?.cancel();
    stopRealtimeSync();
    stopConnectivityMonitoring();
    super.dispose();
  }
}
