import 'dart:convert';

import '../../core/services/crypto_isolate_service.dart';
import '../../core/time/clock.dart';
import '../../domain/models/clinical_encounter.dart';
import '../local/clinical_drafts_dao.dart';
import '../services/background_task_service_contract.dart';
import '../services/clinical_draft_storage.dart';
import '../services/clinical_encounter_service.dart';

/// Single source of truth for created clinical encounters and their preventive drafts.
class ClinicalEncounterRepository {
  ClinicalEncounterRepository({
    required ClinicalEncounterService service,
    IBackgroundTaskService? backgroundTaskService,
    ClinicalDraftStorage? draftStorage,
    ClinicalDraftsDao? clinicalDraftsDao,
    CryptoIsolateService? cryptoService,
    Clock clock = Clock.system,
  }) : _service = service,
       _backgroundTaskService = backgroundTaskService,
       _draftStorage = draftStorage,
       _clinicalDraftsDao = clinicalDraftsDao,
       _cryptoService = cryptoService,
       _clock = clock;

  final ClinicalEncounterService _service;
  final IBackgroundTaskService? _backgroundTaskService;
  final ClinicalDraftStorage? _draftStorage;
  final ClinicalDraftsDao? _clinicalDraftsDao;
  final CryptoIsolateService? _cryptoService;
  final Clock _clock;
  final Map<String, List<ClinicalEncounter>> _encountersByPatient = {};
  final Map<String, ClinicalEncounterDraft> _memoryDrafts = {};

  CryptoIsolateService get _effectiveCrypto =>
      _cryptoService ?? const CryptoIsolateService();

  void clearCache() {
    _encountersByPatient.clear();
    _memoryDrafts.clear();
  }

  /// Clears in-memory cache, SQLite drafts DAO, and encrypted draft storage.
  Future<void> clearAllStorage() async {
    clearCache();
    await _clinicalDraftsDao?.clear();
    await _draftStorage?.clearAllDrafts();
  }

  List<ClinicalEncounter> getEncountersForPatient(String patientId) =>
      List.unmodifiable(_encountersByPatient[patientId] ?? const []);

  Future<List<ClinicalEncounter>> fetchEncountersForPatient(
    String patientId,
  ) async {
    final rawList = await _service.getEncounters(patientId: patientId);
    final encounters = rawList.map(_mapEncounter).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    _encountersByPatient[patientId] = encounters;
    return List.unmodifiable(encounters);
  }

  /// Queries `GET /encounters` with optional [patientId], [practitionerId], and
  /// [date] (`YYYY-MM-DD`) filters, updating per-patient caches.
  Future<List<ClinicalEncounter>> fetchEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async {
    final rawList = await _service.getEncounters(
      patientId: patientId,
      practitionerId: practitionerId,
      date: date,
    );
    final encounters = rawList.map(_mapEncounter).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    for (final encounter in encounters) {
      final pid = encounter.patientId;
      if (pid == null || pid.isEmpty) continue;
      final existing = _encountersByPatient.putIfAbsent(pid, () => []);
      final index = existing.indexWhere((item) => item.id == encounter.id);
      if (index >= 0) {
        existing[index] = encounter;
      } else {
        existing.add(encounter);
      }
      existing.sort((a, b) => b.date.compareTo(a.date));
    }

    return List.unmodifiable(encounters);
  }

  Future<void> saveDraft(ClinicalEncounterDraft draft) async {
    _memoryDrafts[draft.appointmentId] = draft;
    final jsonStr = jsonEncode(draft.toJson());
    final dao = _clinicalDraftsDao;
    if (dao != null) {
      final encryptedPayload = await _effectiveCrypto.encrypt(jsonStr);
      await dao.upsert(
        CachedClinicalDraftRecord(
          draftKey: 'encounter_${draft.appointmentId}',
          appointmentId: draft.appointmentId,
          patientId: draft.patientId,
          systolicPressure: draft.vitals.systolicPressure,
          diastolicPressure: draft.vitals.diastolicPressure,
          weight: draft.vitals.weight,
          temperature: draft.vitals.temperature,
          isSynced: false,
          updatedAt: draft.updatedAt,
          encryptedPayload: encryptedPayload,
        ),
      );
    }
    final storage = _draftStorage;
    if (storage != null) {
      await storage.saveDraft('encounter_${draft.appointmentId}', jsonStr);
    }
  }

  Future<ClinicalEncounterDraft?> loadDraft(String appointmentId) async {
    if (_memoryDrafts.containsKey(appointmentId)) {
      return _memoryDrafts[appointmentId];
    }
    final dao = _clinicalDraftsDao;
    if (dao != null) {
      final record = await dao.getByKey('encounter_$appointmentId');
      if (record != null) {
        try {
          final jsonText = await _effectiveCrypto.decrypt(
            record.encryptedPayload,
          );
          final map = jsonDecode(jsonText) as Map<String, dynamic>;
          final draft = ClinicalEncounterDraft.fromJson(map);
          _memoryDrafts[appointmentId] = draft;
          return draft;
        } catch (_) {
          // Ignore corrupted or invalidated-key drafts.
        }
      }
    }
    final storage = _draftStorage;
    if (storage != null) {
      final raw = await storage.loadDraft('encounter_$appointmentId');
      if (raw != null) {
        try {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          final draft = ClinicalEncounterDraft.fromJson(map);
          _memoryDrafts[appointmentId] = draft;
          return draft;
        } catch (_) {}
      }
    }
    return null;
  }

  Future<void> clearDraft(String appointmentId) async {
    _memoryDrafts.remove(appointmentId);
    await _clinicalDraftsDao?.deleteByKey('encounter_$appointmentId');
    final storage = _draftStorage;
    if (storage != null) {
      await storage.clearDraft('encounter_$appointmentId');
    }
  }

  Future<ClinicalEncounter> createEncounter({
    required String patientId,
    required String professionalId,
    required String doctorName,
    required String specialty,
    required String appointmentId,
    required String reason,
    required FormVitals vitals,
    required FormSoap soap,
  }) async {
    final encounterData = {
      'patient_id': patientId,
      'professional_id': professionalId,
      'doctor_name': doctorName,
      'specialty': specialty,
      'appointment_id': appointmentId,
      'reason': reason,
      'vitals': {
        'systolic_pressure': vitals.systolicPressure,
        'diastolic_pressure': vitals.diastolicPressure,
        'weight': vitals.weight,
        'temperature': vitals.temperature,
      },
      'soap': {
        'subjective': soap.subjective,
        'objective': soap.objective,
        'assessment': soap.assessment,
        'plan': soap.plan,
      },
    };

    Map<String, dynamic> raw;
    final encounterJson = jsonEncode(encounterData);
    try {
      raw = await _service.createEncounter(encounterData: encounterData);
      await _clinicalDraftsDao?.deleteByKey('pending_soap_encounter');
      await _draftStorage?.clearDraft('pending_soap_encounter');
    } catch (_) {
      final dao = _clinicalDraftsDao;
      if (dao != null) {
        final encryptedPayload = await _effectiveCrypto.encrypt(encounterJson);
        await dao.upsert(
          CachedClinicalDraftRecord(
            draftKey: 'pending_soap_encounter',
            appointmentId: appointmentId,
            patientId: patientId,
            systolicPressure: vitals.systolicPressure,
            diastolicPressure: vitals.diastolicPressure,
            weight: vitals.weight,
            temperature: vitals.temperature,
            isSynced: false,
            updatedAt: _clock.now(),
            encryptedPayload: encryptedPayload,
          ),
        );
      }
      await _draftStorage?.saveDraft('pending_soap_encounter', encounterJson);
      if (_backgroundTaskService != null) {
        await _backgroundTaskService.registerOneOffTask(
          uniqueName: 'sync_soap_${DateTime.now().millisecondsSinceEpoch}',
          taskName: 'upload_soap_note',
          inputData: encounterData,
          requiresNetworkConnected: true,
          requiresBatteryNotLow: true,
        );
      }
      rethrow;
    }

    final encounter = _mapEncounter(raw);
    final patientEncounters = _encountersByPatient.putIfAbsent(
      patientId,
      () => [],
    );
    patientEncounters.insert(0, encounter);
    return encounter;
  }

  /// Active foreground reconciliation (onResume): Drains and syncs any pending
  /// encounters stored in [ClinicalDraftStorage].
  ///
  /// On success:
  /// - Clears local pending draft from [ClinicalDraftStorage].
  /// - Cancels any pending background one-off tasks in [IBackgroundTaskService].
  /// - Caches the created encounter in memory.
  /// - Returns `true`.
  ///
  /// On failure:
  /// - Retains draft in [ClinicalDraftStorage] for future Workmanager or onResume attempts.
  /// - Returns `false`.
  Future<bool> syncPendingEncounters({
    String key = 'pending_soap_encounter',
  }) async {
    final storage = _draftStorage;
    final dao = _clinicalDraftsDao;
    if (storage == null && dao == null) return true;

    String? rawString;
    if (dao != null) {
      final daoRecord = await dao.getByKey(key);
      if (daoRecord != null) {
        try {
          rawString = await _effectiveCrypto.decrypt(
            daoRecord.encryptedPayload,
          );
        } catch (_) {
          rawString = null;
        }
      }
    }
    rawString ??= await storage?.loadDraft(key);
    if (rawString == null || rawString.isEmpty) {
      return true; // Idempotent success: nothing to sync
    }

    try {
      final pendingData = jsonDecode(rawString) as Map<String, dynamic>;
      final raw = await _service.createEncounter(encounterData: pendingData);
      await dao?.deleteByKey(key);
      await storage?.clearDraft(key);

      if (_backgroundTaskService != null) {
        await _backgroundTaskService.cancelAllTasks();
      }

      final encounter = _mapEncounter(raw);
      final targetPatientId =
          _extractNullableId(raw['patientId'] ?? raw['patient_id']) ??
          encounter.patientId ??
          'unknown';
      final patientEncounters = _encountersByPatient.putIfAbsent(
        targetPatientId,
        () => [],
      );
      if (!patientEncounters.any((e) => e.id == encounter.id)) {
        patientEncounters.insert(0, encounter);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  ClinicalEncounter _mapEncounter(Map<String, dynamic> raw) {
    final vitals = raw['vitals'] is Map
        ? Map<String, dynamic>.from(raw['vitals'] as Map)
        : const <String, dynamic>{};
    final soap = raw['soap'] is Map
        ? Map<String, dynamic>.from(raw['soap'] as Map)
        : const <String, dynamic>{};

    final rawPatient =
        raw['patientId'] ?? raw['pacienteId'] ?? raw['patient_id'];
    final rawPractitioner =
        raw['practitionerId'] ?? raw['profesionalId'] ?? raw['professional_id'];
    final rawAppointment = raw['appointmentId'] ?? raw['appointment_id'];

    final rawDate = (raw['date'] ?? raw['fecha'] ?? raw['createdAt'] ?? '')
        .toString();

    return ClinicalEncounter(
      id: (raw['_id'] ?? raw['id'] ?? '').toString(),
      patientId: _extractNullableId(rawPatient),
      patientName: _resolvePatientName(rawPatient),
      patientDni: _resolvePatientDni(rawPatient),
      professionalId: _extractNullableId(rawPractitioner),
      appointmentId: _extractNullableId(rawAppointment),
      doctorName: _resolveDoctorName(
        rawPractitioner,
        fallback: raw['doctor_name']?.toString(),
      ),
      specialty: _resolveSpecialty(
        raw,
        practitioner: rawPractitioner,
        appointment: rawAppointment,
      ),
      reason:
          (raw['reasonForVisit'] ??
                  raw['motivoConsulta'] ??
                  raw['reason'] ??
                  '')
              .toString(),
      date: DateTime.tryParse(rawDate) ?? DateTime.now(),
      vitals: FormVitals(
        systolicPressure:
            ((vitals['systolicBP'] ??
                        vitals['presionSistolica'] ??
                        vitals['systolic_pressure'] ??
                        0)
                    as num)
                .toInt(),
        diastolicPressure:
            ((vitals['diastolicBP'] ??
                        vitals['presionDiastolica'] ??
                        vitals['diastolic_pressure'] ??
                        0)
                    as num)
                .toInt(),
        weight: ((vitals['weight'] ?? vitals['peso'] ?? 0) as num).toDouble(),
        temperature:
            ((vitals['temperature'] ?? vitals['temperatura'] ?? 0) as num)
                .toDouble(),
      ),
      soap: FormSoap(
        subjective: (soap['subjective'] ?? soap['subjetivo'] ?? '').toString(),
        objective: (soap['objective'] ?? soap['objetivo'] ?? '').toString(),
        assessment: (soap['assessment'] ?? soap['apreciacion'] ?? '')
            .toString(),
        plan: (soap['plan'] ?? '').toString(),
      ),
    );
  }

  String? _extractNullableId(dynamic rawValue) {
    if (rawValue == null) return null;
    if (rawValue is Map) {
      final id = (rawValue['_id'] ?? rawValue['id'])?.toString();
      return (id == null || id.isEmpty) ? null : id;
    }
    final value = rawValue.toString();
    return value.isEmpty ? null : value;
  }

  String? _resolvePatientName(dynamic rawPatient) {
    if (rawPatient is! Map) return null;
    final firstName = (rawPatient['firstName'] ?? rawPatient['nombre'] ?? '')
        .toString()
        .trim();
    final lastName = (rawPatient['lastName'] ?? rawPatient['apellido'] ?? '')
        .toString()
        .trim();
    final combined = [
      firstName,
      lastName,
    ].where((part) => part.isNotEmpty).join(' ');
    if (combined.isNotEmpty) return combined;
    final name = (rawPatient['name'] ?? '').toString().trim();
    return name.isEmpty ? null : name;
  }

  String? _resolvePatientDni(dynamic rawPatient) {
    if (rawPatient is! Map) return null;
    final dni = (rawPatient['dni'] ?? '').toString().trim();
    return dni.isEmpty ? null : dni;
  }

  String _resolveDoctorName(dynamic rawDoctor, {String? fallback}) {
    if (rawDoctor is Map) {
      final firstName = (rawDoctor['firstName'] ?? rawDoctor['nombre'] ?? '')
          .toString()
          .trim();
      final lastName = (rawDoctor['lastName'] ?? rawDoctor['apellido'] ?? '')
          .toString()
          .trim();
      final combined = [
        firstName,
        lastName,
      ].where((part) => part.isNotEmpty).join(' ');
      if (combined.isNotEmpty) return combined;
    }
    if (fallback != null && fallback.trim().isNotEmpty) {
      return fallback.trim();
    }
    if (rawDoctor is String && rawDoctor.trim().isNotEmpty) {
      return rawDoctor.trim();
    }
    return 'Profesional de salud';
  }

  String _resolveSpecialty(
    Map<String, dynamic> raw, {
    dynamic practitioner,
    dynamic appointment,
  }) {
    final direct = (raw['specialty'] ?? raw['especialidad'] ?? '')
        .toString()
        .trim();
    if (direct.isNotEmpty) return direct;

    if (appointment is Map) {
      final appointmentSpecialty =
          (appointment['specialty'] ?? appointment['especialidad'] ?? '')
              .toString()
              .trim();
      if (appointmentSpecialty.isNotEmpty) return appointmentSpecialty;
    }

    if (practitioner is Map) {
      final specialties =
          practitioner['specialties'] ?? practitioner['especialidades'];
      if (specialties is List && specialties.isNotEmpty) {
        final first = specialties.first.toString().trim();
        if (first.isNotEmpty) return first;
      }
    }

    return 'Consulta Médica';
  }
}
