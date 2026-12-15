import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../core/utils/sync_time_formatter.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/medical_history_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/clinical_encounter.dart';
import '../../../domain/models/medical_problem.dart';
import '../../../domain/models/patient_medical_history.dart';
import '../../core/enums/loading_status.dart';

class MedicalHistoryViewModel extends ChangeNotifier {
  MedicalHistoryViewModel({
    required MedicalHistoryRepository repository,
    ClinicalEventBus? eventBus,
    Duration requestTimeout = const Duration(seconds: 10),
  }) : _repository = repository,
       _eventBus = eventBus,
       _requestTimeout = requestTimeout {
    _eventSub = _eventBus?.on<ClinicalEvent>().listen((event) {
      switch (event) {
        case MedicalRecordUpdated() ||
            ClinicalEncounterCreated() ||
            ExternalSyncRequested():
          load(forceRefresh: true, silent: hasCachedData);
        case AppointmentBooked() ||
            AppointmentCancelled() ||
            SessionExpired() ||
            PatientRegistered() ||
            DoctorScheduleUpdated():
          break;
      }
    });
  }

  final MedicalHistoryRepository _repository;
  final ClinicalEventBus? _eventBus;
  final Duration _requestTimeout;
  StreamSubscription<ClinicalEvent>? _eventSub;
  bool _isLoading = false;
  bool _disposed = false;

  LoadingStatus _status = LoadingStatus.loading;
  LoadingStatus get status => _status;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  PatientMedicalHistory _history = PatientMedicalHistory.empty;
  PatientMedicalHistory get history => _history;

  List<ClinicalEncounter> get encounters =>
      List.unmodifiable(_history.encounters);

  List<MedicalProblem> get medicalProblems =>
      List.unmodifiable(_history.medicalProblems);

  List<ClinicalPrescription> get prescriptions =>
      List.unmodifiable(_history.prescriptions);

  bool get hasCachedData => _history.isNotEmpty;

  MedicalProblemCategory? _selectedProblemCategory;
  MedicalProblemCategory? get selectedProblemCategory =>
      _selectedProblemCategory;

  List<MedicalProblem> get filteredMedicalProblems {
    final category = _selectedProblemCategory;
    if (category == null) {
      return medicalProblems;
    }
    return List.unmodifiable(
      _history.medicalProblems.where((p) => p.category == category).toList(),
    );
  }

  void selectProblemCategory(MedicalProblemCategory? category) {
    if (_selectedProblemCategory == category) return;
    _selectedProblemCategory = category;
    notifyListeners();
  }

  ClinicalEncounter? findEncounterById(String id) {
    for (final encounter in _history.encounters) {
      if (encounter.id == id) {
        return encounter;
      }
    }
    return null;
  }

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
      _history = await _repository
          .getMedicalHistory(forceRefresh: forceRefresh)
          .timeout(_requestTimeout);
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
        _errorMessage = 'No se pudo cargar tu historia clínica.';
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

  @override
  void dispose() {
    _disposed = true;
    _eventSub?.cancel();
    super.dispose();
  }
}
