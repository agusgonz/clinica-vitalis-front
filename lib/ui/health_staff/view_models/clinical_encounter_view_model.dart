import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/services/clinical_event_bus.dart';
import '../../../data/network/exceptions/api_exception.dart';
import '../../../data/repositories/clinical_encounter_repository.dart';
import '../../../data/repositories/medical_problem_repository.dart';
import '../../../domain/events/clinical_events.dart';
import '../../../domain/models/clinical_encounter.dart';
import '../../../domain/models/medical_document.dart';
import '../../../domain/models/medical_problem.dart';
import '../../core/enums/loading_status.dart';

/// A diagnosis queued in the encounter form to be persisted together with the encounter.
class PendingMedicalProblem {
  const PendingMedicalProblem({required this.title, required this.category});

  final String title;
  final MedicalProblemCategory category;
}

/// State and commands for a patient's clinical encounter form.
class ClinicalEncounterViewModel extends ChangeNotifier {
  ClinicalEncounterViewModel({
    required ClinicalEncounterRepository encounterRepository,
    required MedicalProblemRepository medicalProblemRepository,
    ClinicalEventBus? eventBus,
  }) : _encounterRepository = encounterRepository,
       _medicalProblemRepository = medicalProblemRepository,
       _eventBus = eventBus;

  final ClinicalEncounterRepository _encounterRepository;
  final MedicalProblemRepository _medicalProblemRepository;
  final ClinicalEventBus? _eventBus;

  LoadingStatus _status = LoadingStatus.initial;
  LoadingStatus get status => _status;
  LoadingStatus _directoryStatus = LoadingStatus.initial;
  LoadingStatus get directoryStatus => _directoryStatus;
  String? _errorMessage;
  String? get errorMessage => _errorMessage;
  String? _directoryErrorMessage;
  String? get directoryErrorMessage => _directoryErrorMessage;
  ClinicalEncounter? _latestEncounter;
  ClinicalEncounter? get latestEncounter => _latestEncounter;
  List<MedicalDocument> _documents = [];
  List<MedicalDocument> get documents => List.unmodifiable(_documents);
  List<MedicalProblem> _problems = [];
  List<MedicalProblem> get problems => List.unmodifiable(_problems);
  List<PendingMedicalProblem> _pendingProblems = [];
  List<PendingMedicalProblem> get pendingProblems =>
      List.unmodifiable(_pendingProblems);
  List<ClinicalEncounter> _savedEncounters = [];
  List<ClinicalEncounter> get savedEncounters =>
      List.unmodifiable(_savedEncounters);
  List<ClinicalEncounter> _practitionerEncounters = [];
  List<ClinicalEncounter> get practitionerEncounters =>
      List.unmodifiable(_practitionerEncounters);
  ClinicalEncounter? get latestSavedEncounter =>
      _savedEncounters.isEmpty ? null : _savedEncounters.first;

  void addPendingProblem({
    required String title,
    required MedicalProblemCategory category,
  }) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) {
      _errorMessage = 'Ingresa el diagnóstico o problema médico.';
      notifyListeners();
      return;
    }
    final alreadyQueued = _pendingProblems.any(
      (item) =>
          item.title.toLowerCase() == trimmed.toLowerCase() &&
          item.category == category,
    );
    if (alreadyQueued) return;
    _errorMessage = null;
    _pendingProblems = [
      ..._pendingProblems,
      PendingMedicalProblem(title: trimmed, category: category),
    ];
    notifyListeners();
  }

  void removePendingProblemAt(int index) {
    if (index < 0 || index >= _pendingProblems.length) return;
    final next = List<PendingMedicalProblem>.from(_pendingProblems);
    next.removeAt(index);
    _pendingProblems = next;
    notifyListeners();
  }

  void clearPendingProblems() {
    if (_pendingProblems.isEmpty) return;
    _pendingProblems = [];
    notifyListeners();
  }

  List<ClinicalEncounter> encountersForPatient(String patientId) {
    final encounters = [
      ..._encounterRepository.getEncountersForPatient(patientId),
    ];
    final latestEncounter = _latestEncounter;
    if (latestEncounter?.patientId == patientId &&
        !encounters.any((encounter) => encounter.id == latestEncounter!.id)) {
      encounters.add(latestEncounter!);
    }
    encounters.sort((first, second) => second.date.compareTo(first.date));
    return List.unmodifiable(encounters);
  }

  /// Loads encounters for the practitioner directory tab via `GET /encounters`.
  Future<void> loadPractitionerEncounters({
    String? practitionerId,
    String? date,
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh &&
        _directoryStatus == LoadingStatus.success &&
        _practitionerEncounters.isNotEmpty) {
      return;
    }
    if (_directoryStatus == LoadingStatus.loading) return;
    _directoryStatus = LoadingStatus.loading;
    _directoryErrorMessage = null;
    notifyListeners();
    try {
      final fetched = await _encounterRepository.fetchEncounters(
        practitionerId: practitionerId,
        date: date,
      );
      _practitionerEncounters = fetched;
      _directoryStatus = LoadingStatus.success;
    } on TimeoutException {
      _directoryErrorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _directoryStatus = LoadingStatus.error;
    } on TimeoutNetworkException catch (e) {
      _directoryErrorMessage = e.message;
      _directoryStatus = LoadingStatus.error;
    } on ApiException catch (e) {
      _directoryErrorMessage = e.message;
      _directoryStatus = LoadingStatus.error;
    } catch (_) {
      _directoryErrorMessage = 'No se pudieron cargar los encuentros clínicos.';
      _directoryStatus = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  Future<void> loadContext({required String patientId}) async {
    final cleanPatientId = patientId.trim();
    if (cleanPatientId.isEmpty) {
      _latestEncounter = null;
      _documents = const [];
      _problems = const [];
      _savedEncounters = const [];
      _errorMessage = 'No se pudo identificar al paciente.';
      _status = LoadingStatus.error;
      notifyListeners();
      return;
    }

    _status = LoadingStatus.loading;
    _errorMessage = null;
    _pendingProblems = [];
    notifyListeners();
    try {
      final results = await Future.wait<Object>([
        _loadPatientEncounters(cleanPatientId),
        _medicalProblemRepository.getProblems(patientId: cleanPatientId),
      ]);
      final remoteEncounters = results[0] as List<ClinicalEncounter>;
      final problems = results[1] as List<MedicalProblem>;

      _latestEncounter = remoteEncounters.isNotEmpty
          ? remoteEncounters.first
          : null;
      _documents = _documentsFromEncounters(remoteEncounters);
      _problems = problems
          .where((problem) => problem.patientId == cleanPatientId)
          .toList(growable: false);
      _savedEncounters = remoteEncounters;
      _status = LoadingStatus.success;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
    } catch (_) {
      _errorMessage = 'No se pudo cargar el contexto clínico del paciente.';
      _status = LoadingStatus.error;
    } finally {
      notifyListeners();
    }
  }

  Future<List<ClinicalEncounter>> _loadPatientEncounters(
    String patientId,
  ) async {
    try {
      return await _encounterRepository.fetchEncountersForPatient(patientId);
    } catch (_) {
      final cached = _encounterRepository.getEncountersForPatient(patientId);
      if (cached.isNotEmpty) {
        return cached;
      }
      rethrow;
    }
  }

  List<MedicalDocument> _documentsFromEncounters(
    List<ClinicalEncounter> encounters,
  ) {
    final documents = <MedicalDocument>[];
    for (final encounter in encounters) {
      final date =
          '${encounter.date.day.toString().padLeft(2, '0')}/${encounter.date.month.toString().padLeft(2, '0')}/${encounter.date.year}';
      documents.add(
        MedicalDocument(
          id: encounter.id,
          title: encounter.reason.isNotEmpty
              ? encounter.reason
              : 'Informe de Consulta',
          subtitle: '${encounter.doctorName} • $date',
          type: DocumentType.report,
          date: date,
          buttonLabel: 'Ver',
        ),
      );
      if (encounter.soap.plan.trim().isNotEmpty) {
        documents.add(
          MedicalDocument(
            id: 'rec_${encounter.id}',
            title: encounter.reason.isNotEmpty
                ? 'Receta: ${encounter.reason}'
                : 'Indicaciones Médicas',
            subtitle: '${encounter.soap.plan} • ${encounter.doctorName}',
            type: DocumentType.prescription,
            date: date,
            buttonLabel: 'QR',
          ),
        );
      }
    }
    return documents;
  }

  Future<bool> saveEncounter({
    required String patientId,
    required String professionalId,
    required String doctorName,
    required String specialty,
    required String appointmentId,
    required String reason,
    required FormVitals vitals,
    required FormSoap soap,
  }) async {
    if (_status == LoadingStatus.loading) return false;
    final validationError = _validateEncounter(
      reason: reason,
      vitals: vitals,
      soap: soap,
    );
    if (validationError != null) {
      _errorMessage = validationError;
      notifyListeners();
      return false;
    }

    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();
    try {
      final encounter = await _encounterRepository.createEncounter(
        patientId: patientId,
        professionalId: professionalId,
        doctorName: doctorName,
        specialty: specialty,
        appointmentId: appointmentId,
        reason: reason.trim(),
        vitals: vitals,
        soap: soap,
      );
      _savedEncounters = [encounter, ..._savedEncounters];
      if (!_practitionerEncounters.any((item) => item.id == encounter.id)) {
        _practitionerEncounters = [encounter, ..._practitionerEncounters];
      }
      _latestEncounter = encounter;
      if (_pendingProblems.isNotEmpty) {
        final remaining = <PendingMedicalProblem>[];
        var createdAnyProblem = false;
        for (final pending in _pendingProblems) {
          try {
            final created = await _medicalProblemRepository.createProblem(
              patientId: patientId,
              title: pending.title,
              category: pending.category,
              encounterId: encounter.id,
            );
            _problems = [..._problems, created];
            createdAnyProblem = true;
          } catch (_) {
            remaining.add(pending);
          }
        }
        _pendingProblems = remaining;
        if (createdAnyProblem) {
          _eventBus?.emit(MedicalRecordUpdated(patientId));
        }
      }
      await _encounterRepository.clearDraft(appointmentId);
      _eventBus?.emit(
        ClinicalEncounterCreated(
          encounterId: encounter.id,
          patientId: patientId,
        ),
      );
      _status = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo registrar el encuentro clínico.';
      _status = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  Future<void> saveDraft({
    required String appointmentId,
    required String patientId,
    required String reason,
    required FormVitals vitals,
    required FormSoap soap,
  }) async {
    final draft = ClinicalEncounterDraft(
      appointmentId: appointmentId,
      patientId: patientId,
      reason: reason,
      vitals: vitals,
      soap: soap,
      updatedAt: DateTime.now(),
    );
    await _encounterRepository.saveDraft(draft);
  }

  Future<ClinicalEncounterDraft?> loadDraft(String appointmentId) =>
      _encounterRepository.loadDraft(appointmentId);

  Future<void> clearDraft(String appointmentId) =>
      _encounterRepository.clearDraft(appointmentId);

  Future<bool> addMedicalProblem({
    required String patientId,
    required String title,
    required MedicalProblemCategory category,
    required String encounterId,
  }) async {
    if (_status == LoadingStatus.loading) return false;
    if (title.trim().isEmpty) {
      _errorMessage = 'Ingresa el diagnóstico o problema médico.';
      notifyListeners();
      return false;
    }
    _status = LoadingStatus.loading;
    _errorMessage = null;
    notifyListeners();
    try {
      final problem = await _medicalProblemRepository.createProblem(
        patientId: patientId,
        title: title,
        category: category,
        encounterId: encounterId,
      );
      _problems = [..._problems, problem];
      _eventBus?.emit(MedicalRecordUpdated(patientId));
      _status = LoadingStatus.success;
      return true;
    } on TimeoutException {
      _errorMessage = 'La conexión es lenta. Por favor, reintenta.';
      _status = LoadingStatus.error;
      return false;
    } on TimeoutNetworkException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
      return false;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _status = LoadingStatus.error;
      return false;
    } catch (_) {
      _errorMessage = 'No se pudo guardar el problema médico.';
      _status = LoadingStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  String? _validateEncounter({
    required String reason,
    required FormVitals vitals,
    required FormSoap soap,
  }) {
    if (reason.trim().isEmpty) {
      return 'Ingresa el motivo de consulta.';
    }
    final vitalsError = vitals.validate();
    if (vitalsError != null) {
      return vitalsError;
    }
    if ([
      soap.subjective,
      soap.objective,
      soap.assessment,
      soap.plan,
    ].any((section) => section.trim().isEmpty)) {
      return 'Completa las cuatro secciones de la evolución SOAP.';
    }
    return null;
  }

  /// Foreground reconciliation (`onResume`): syncs stored pending encounters.
  Future<bool> reconcilePendingEncounters() async {
    final success = await _encounterRepository.syncPendingEncounters();
    if (success) {
      notifyListeners();
    }
    return success;
  }
}
