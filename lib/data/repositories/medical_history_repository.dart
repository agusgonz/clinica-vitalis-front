import 'dart:convert';

import '../../core/platform/app_capabilities.dart';
import '../../core/services/crypto_isolate_service.dart';
import '../../core/time/clock.dart';
import '../../core/utils/sync_time_formatter.dart';
import '../../domain/models/clinical_encounter.dart';
import '../../domain/models/medical_document.dart';
import '../../domain/models/medical_problem.dart';
import '../../domain/models/patient_medical_history.dart';
import '../local/medical_documents_dao.dart';
import '../services/medical_history_service.dart';
import '../services/patient_encrypted_storage.dart';
import '../services/preferences_service.dart';

/// Repository acting as the single source of truth for clinical history and encounters.
class MedicalHistoryRepository {
  MedicalHistoryRepository({
    required IMedicalHistoryService service,
    AppCapabilities? capabilities,
    PatientEncryptedStorage? encryptedStorage,
    MedicalDocumentsDao? medicalDocumentsDao,
    CryptoIsolateService? cryptoService,
    PreferencesService? preferencesService,
    Clock clock = Clock.system,
  }) : _service = service,
       _capabilities = capabilities,
       _encryptedStorage = encryptedStorage,
       _medicalDocumentsDao = medicalDocumentsDao,
       _cryptoService = cryptoService,
       _preferencesService = preferencesService,
       _clock = clock;

  static const String _historySnapshotId = 'history_snapshot';
  static const String _historySnapshotDocType = 'history_snapshot';

  final IMedicalHistoryService _service;
  final AppCapabilities? _capabilities;
  final PatientEncryptedStorage? _encryptedStorage;
  final MedicalDocumentsDao? _medicalDocumentsDao;
  final CryptoIsolateService? _cryptoService;
  final PreferencesService? _preferencesService;
  final Clock _clock;

  List<MedicalDocument>? _cache;
  PatientMedicalHistory? _historyCache;
  ClinicalEncounter? _latestEncounterCache;

  CryptoIsolateService get _effectiveCrypto =>
      _cryptoService ?? const CryptoIsolateService();

  void clearCache() {
    _cache = null;
    _historyCache = null;
    _latestEncounterCache = null;
  }

  /// Clears in-memory cache, SQLite DAO, and encrypted document storage.
  Future<void> clearAllStorage() async {
    clearCache();
    await _medicalDocumentsDao?.clear();
    await _encryptedStorage?.clearPrescriptions();
  }

  /// Retrieves the timestamp of the last prescriptions/documents synchronization.
  Future<DateTime?> getLastSyncTime() async {
    final prefSync = await _preferencesService?.getLastSyncHistory();
    if (prefSync != null) {
      return prefSync;
    }
    return _encryptedStorage?.loadLastSync('prescriptions');
  }

  /// Retrieves the formatted synchronization timestamp:
  /// `"Última sincronización: DD/MM/AAAA a las HH:MM hs"`.
  Future<String?> getLastSyncFormatted() async {
    final time = await getLastSyncTime();
    if (time == null) return null;
    return SyncTimeFormatter.format(time);
  }

  /// Fetches the complete structured [PatientMedicalHistory] from the backend,
  /// persisting an AES-256 encrypted snapshot in SQLite for offline resilience.
  Future<PatientMedicalHistory> getMedicalHistory({
    bool forceRefresh = false,
  }) async {
    final cached = _historyCache;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    try {
      final raw = await _service.getMedicalHistory();
      final history = _mapToPatientMedicalHistory(raw);
      _historyCache = history;
      if (history.encounters.isNotEmpty) {
        _latestEncounterCache = history.encounters.first;
      }
      await _persistHistorySnapshotLocally(history);
      return history;
    } catch (_) {
      final localSnapshot = await _loadHistorySnapshotFromDao();
      if (localSnapshot != null) {
        _historyCache = localSnapshot;
        return localSnapshot;
      }
      if (cached != null) {
        return cached;
      }
      rethrow;
    }
  }

  /// Fetches clinical history records mapped to [MedicalDocument] items.
  Future<List<MedicalDocument>> getRecords({bool forceRefresh = false}) async {
    final cached = _cache;
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    try {
      final raw = await _service.getRecords();
      final documents = raw.map(_mapToDocument).toList();

      _cache = documents;
      await _persistDocumentsLocally(documents);
      await _encryptedStorage?.savePrescriptions(documents);
      return documents;
    } catch (_) {
      final daoDocuments = await _loadDocumentsFromDao();
      if (daoDocuments.isNotEmpty) {
        _cache = daoDocuments;
        return daoDocuments;
      }
      final local = await _encryptedStorage?.loadPrescriptions();
      if (local != null && local.isNotEmpty) {
        _cache = local;
        return local;
      }
      if (cached != null) {
        return cached;
      }
      rethrow;
    }
  }

  Future<void> _persistHistorySnapshotLocally(
    PatientMedicalHistory history,
  ) async {
    final dao = _medicalDocumentsDao;
    final now = _clock.now();
    if (dao != null) {
      final encryptedPayload = await _effectiveCrypto.encrypt(
        jsonEncode(history.toJson()),
      );
      await dao.upsertAll([
        CachedMedicalDocumentRecord(
          id: _historySnapshotId,
          patientId: 'self',
          docType: _historySnapshotDocType,
          title: 'Historia Clínica',
          documentDate: _formatDisplayDate(now.toIso8601String()),
          isCritical: false,
          updatedAt: now,
          encryptedPayload: encryptedPayload,
        ),
      ]);
    }
    await _preferencesService?.setLastSyncHistory(now);
  }

  Future<PatientMedicalHistory?> _loadHistorySnapshotFromDao() async {
    final dao = _medicalDocumentsDao;
    if (dao == null) {
      return null;
    }
    final record = await dao.getById(_historySnapshotId);
    if (record == null) {
      return null;
    }
    try {
      final jsonText = await _effectiveCrypto.decrypt(record.encryptedPayload);
      final map = jsonDecode(jsonText) as Map<String, dynamic>;
      return PatientMedicalHistory.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  Future<void> _persistDocumentsLocally(List<MedicalDocument> documents) async {
    final dao = _medicalDocumentsDao;
    final now = _clock.now();
    if (dao != null) {
      final records = <CachedMedicalDocumentRecord>[];
      for (final doc in documents) {
        final encryptedPayload = await _effectiveCrypto.encrypt(
          jsonEncode(doc.toJson()),
        );
        records.add(
          CachedMedicalDocumentRecord(
            id: doc.id,
            patientId: 'self',
            docType: doc.type.name,
            title: doc.title,
            documentDate: doc.date,
            isCritical: doc.type == DocumentType.prescription,
            updatedAt: now,
            encryptedPayload: encryptedPayload,
          ),
        );
      }
      await dao.replaceAll(records);
    }
    await _preferencesService?.setLastSyncHistory(now);
  }

  Future<List<MedicalDocument>> _loadDocumentsFromDao() async {
    final dao = _medicalDocumentsDao;
    if (dao == null) {
      return const [];
    }
    final records = await dao.getAll();
    if (records.isEmpty) {
      return const [];
    }
    final result = <MedicalDocument>[];
    for (final record in records) {
      if (record.docType == _historySnapshotDocType) {
        continue;
      }
      try {
        final jsonText = await _effectiveCrypto.decrypt(
          record.encryptedPayload,
        );
        final map = jsonDecode(jsonText) as Map<String, dynamic>;
        result.add(MedicalDocument.fromJson(map));
      } catch (_) {
        // Skip corrupted or un-decryptable entries (e.g. rotated device key).
      }
    }
    return result;
  }

  /// Queries specifically the patient's medical prescriptions.
  Future<List<MedicalDocument>> getPrescriptions({
    bool forceRefresh = false,
  }) async {
    final all = await getRecords(forceRefresh: forceRefresh);
    return all.where((d) => d.type == DocumentType.prescription).toList();
  }

  /// Fetches the most recent [ClinicalEncounter], or `null` when none exists.
  Future<ClinicalEncounter?> getLatestEncounter({
    bool forceRefresh = false,
  }) async {
    if (_latestEncounterCache != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return _latestEncounterCache;
    }

    try {
      final raw = await _service.getLatestEncounter();
      if (raw == null) return _latestEncounterCache;

      final encounter = _mapToEncounter(raw);
      _latestEncounterCache = encounter;
      return encounter;
    } catch (_) {
      if (_latestEncounterCache != null) {
        return _latestEncounterCache;
      }
      rethrow;
    }
  }

  PatientMedicalHistory _mapToPatientMedicalHistory(Map<String, dynamic> raw) {
    final rawEncounters = raw['encounters'] ?? raw['encuentros'];
    final encounters = <ClinicalEncounter>[];
    if (rawEncounters is List) {
      for (final item in rawEncounters) {
        if (item is Map) {
          encounters.add(_mapToEncounter(Map<String, dynamic>.from(item)));
        }
      }
      encounters.sort((a, b) => b.date.compareTo(a.date));
    }

    final rawProblems = raw['medicalProblems'] ?? raw['problemasMedicos'];
    final problems = <MedicalProblem>[];
    if (rawProblems is List) {
      for (final item in rawProblems) {
        if (item is Map) {
          problems.add(_mapToMedicalProblem(Map<String, dynamic>.from(item)));
        }
      }
      problems.sort((a, b) => b.diagnosisDate.compareTo(a.diagnosisDate));
    }

    final rawPrescriptions = raw['prescriptions'] ?? raw['recetas'];
    final prescriptions = <ClinicalPrescription>[];
    if (rawPrescriptions is List) {
      for (final item in rawPrescriptions) {
        if (item is Map) {
          final mapped = _mapToPrescription(Map<String, dynamic>.from(item));
          if (mapped.planInstructions.isNotEmpty) {
            prescriptions.add(mapped);
          }
        }
      }
      prescriptions.sort((a, b) => b.date.compareTo(a.date));
    }

    return PatientMedicalHistory(
      encounters: encounters,
      medicalProblems: problems,
      prescriptions: prescriptions,
    );
  }

  ClinicalEncounter _mapToEncounter(Map<String, dynamic> raw) {
    final vitalsMap = raw['vitals'] is Map
        ? Map<String, dynamic>.from(raw['vitals'] as Map)
        : null;
    final soapMap = raw['soap'] is Map
        ? Map<String, dynamic>.from(raw['soap'] as Map)
        : null;

    final vitals = FormVitals(
      systolicPressure:
          ((vitalsMap?['systolicBP'] ??
                      vitalsMap?['presionSistolica'] ??
                      vitalsMap?['systolic_pressure'] ??
                      0)
                  as num)
              .toInt(),
      diastolicPressure:
          ((vitalsMap?['diastolicBP'] ??
                      vitalsMap?['presionDiastolica'] ??
                      vitalsMap?['diastolic_pressure'] ??
                      0)
                  as num)
              .toInt(),
      weight: ((vitalsMap?['weight'] ?? vitalsMap?['peso'] ?? 0) as num)
          .toDouble(),
      temperature:
          ((vitalsMap?['temperature'] ?? vitalsMap?['temperatura'] ?? 0) as num)
              .toDouble(),
    );

    final soap = FormSoap(
      subjective: (soapMap?['subjective'] ?? soapMap?['subjetivo'] ?? '')
          .toString(),
      objective: (soapMap?['objective'] ?? soapMap?['objetivo'] ?? '')
          .toString(),
      assessment: (soapMap?['assessment'] ?? soapMap?['apreciacion'] ?? '')
          .toString(),
      plan: (soapMap?['plan'] ?? '').toString(),
    );

    final hasVitals =
        vitalsMap != null &&
        vitalsMap.isNotEmpty &&
        (vitals.systolicPressure > 0 ||
            vitals.diastolicPressure > 0 ||
            vitals.weight > 0 ||
            vitals.temperature > 0);
    final hasSoap = soapMap != null && soap.hasContent;

    return ClinicalEncounter(
      id: (raw['_id'] ?? raw['id'] ?? '').toString(),
      patientId: _extractNullableId(
        raw['patientId'] ?? raw['pacienteId'] ?? raw['patient_id'],
      ),
      appointmentId: _extractNullableId(
        raw['appointmentId'] ?? raw['citaId'] ?? raw['appointment_id'],
      ),
      doctorName: _resolveDoctorName(
        raw['practitionerId'] ?? raw['profesionalId'],
        fallback: raw['doctor_name']?.toString(),
      ),
      specialty: _resolveSpecialty(raw),
      reason:
          (raw['reasonForVisit'] ??
                  raw['motivoConsulta'] ??
                  raw['reason'] ??
                  '')
              .toString(),
      date: _parseDate(
        (raw['date'] ?? raw['fecha'] ?? raw['createdAt'] ?? '').toString(),
      ),
      vitals: vitals,
      soap: soap,
      hasVitals: hasVitals,
      hasSoap: hasSoap,
    );
  }

  MedicalProblem _mapToMedicalProblem(Map<String, dynamic> item) {
    final categoryRaw = (item['category'] ?? item['categoria'])?.toString();
    final category = MedicalProblemCategory.fromApi(categoryRaw);
    final rawDate =
        (item['diagnosisDate'] ??
                item['fechaDiagnostico'] ??
                item['diagnosis_date'] ??
                item['createdAt'] ??
                '')
            .toString();

    return MedicalProblem(
      id: (item['_id'] ?? item['id'] ?? '').toString(),
      patientId:
          _extractNullableId(
            item['patientId'] ?? item['pacienteId'] ?? item['patient_id'],
          ) ??
          '',
      title: (item['title'] ?? item['titulo'] ?? '').toString(),
      category: category,
      diagnosisDate: _parseDate(rawDate),
      isActive:
          (item['isActive'] ?? item['activo'] ?? item['is_active']) as bool? ??
          true,
      encounterId: _extractNullableId(
        item['encounterId'] ?? item['encuentroId'] ?? item['encounter_id'],
      ),
    );
  }

  ClinicalPrescription _mapToPrescription(Map<String, dynamic> item) {
    final encounterId =
        (item['encounterId'] ??
                item['encuentroId'] ??
                item['_id'] ??
                item['id'] ??
                '')
            .toString();
    final rawDate = (item['date'] ?? item['fecha'] ?? '').toString();
    final practitionerName = _resolveDoctorName(
      item['practitioner'] ?? item['profesional'],
    );
    final reasonForVisit =
        (item['reasonForVisit'] ?? item['motivoConsulta'] ?? '')
            .toString()
            .trim();
    final planInstructions =
        (item['planInstructions'] ?? item['indicacionesPlan'] ?? '')
            .toString()
            .trim();

    return ClinicalPrescription(
      encounterId: encounterId,
      date: _parseDate(rawDate),
      practitionerName: practitionerName,
      reasonForVisit: reasonForVisit,
      planInstructions: planInstructions,
    );
  }

  MedicalDocument _mapToDocument(Map<String, dynamic> m) {
    final recordType = m['record_type']?.toString();
    if (recordType == 'prescription' ||
        recordType == 'receta' ||
        ((m.containsKey('planInstructions') ||
                m.containsKey('indicacionesPlan')) &&
            !m.containsKey('button_label'))) {
      final rawId =
          (m['encounterId'] ?? m['encuentroId'] ?? m['_id'] ?? m['id'] ?? '')
              .toString();
      final date = _formatDisplayDate(
        (m['date'] ?? m['fecha'] ?? '').toString(),
      );
      final doctorName = _resolveDoctorName(
        m['practitioner'] ?? m['profesional'],
      );
      final reason = (m['reasonForVisit'] ?? m['motivoConsulta'] ?? '')
          .toString()
          .trim();
      final plan = (m['planInstructions'] ?? m['indicacionesPlan'] ?? '')
          .toString()
          .trim();

      final subtitleParts = [
        if (plan.isNotEmpty) plan,
        if (doctorName.isNotEmpty) doctorName,
        if (date.isNotEmpty) date,
      ];

      return MedicalDocument(
        id: 'rec_$rawId',
        title: reason.isNotEmpty ? 'Receta: $reason' : 'Indicaciones Médicas',
        subtitle: subtitleParts.join(' • '),
        type: DocumentType.prescription,
        date: date,
        buttonLabel: 'Ver',
      );
    }

    if (recordType == 'encounter' ||
        recordType == 'encuentro' ||
        ((m.containsKey('reasonForVisit') || m.containsKey('motivoConsulta')) &&
            !m.containsKey('button_label'))) {
      final date = _formatDisplayDate(
        (m['date'] ?? m['fecha'] ?? m['createdAt'] ?? '').toString(),
      );
      final doctorName = _resolveDoctorName(
        m['practitionerId'] ?? m['profesionalId'],
      );
      final reason = (m['reasonForVisit'] ?? m['motivoConsulta'] ?? '')
          .toString()
          .trim();

      final subtitleParts = [
        if (doctorName.isNotEmpty) doctorName,
        if (date.isNotEmpty) date,
      ];

      return MedicalDocument(
        id: (m['_id'] ?? m['id'] ?? '').toString(),
        title: reason.isNotEmpty ? reason : 'Informe de Consulta',
        subtitle: subtitleParts.join(' • '),
        type: DocumentType.report,
        date: date,
        buttonLabel: 'Ver',
      );
    }

    DocumentType type;
    switch (m['type']) {
      case 'report':
        type = DocumentType.report;
        break;
      case 'labTest':
        type = DocumentType.labTest;
        break;
      case 'prescription':
        type = DocumentType.prescription;
        break;
      default:
        type = DocumentType.report;
    }

    return MedicalDocument(
      id: (m['id'] ?? '').toString(),
      title: (m['title'] ?? '').toString(),
      subtitle: (m['subtitle'] ?? '').toString(),
      type: type,
      date: (m['date'] ?? '').toString(),
      buttonLabel: (m['button_label'] ?? 'Ver').toString(),
    );
  }

  String? _extractNullableId(dynamic rawValue) {
    if (rawValue == null) return null;
    if (rawValue is Map) {
      final id = (rawValue['_id'] ?? rawValue['id'])?.toString();
      return (id == null || id.isEmpty) ? null : id;
    }
    final str = rawValue.toString();
    return str.isEmpty ? null : str;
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
    } else if (rawDoctor is String && rawDoctor.trim().isNotEmpty) {
      return rawDoctor.trim();
    }
    if (fallback != null && fallback.trim().isNotEmpty) {
      return fallback.trim();
    }
    return 'Profesional de salud';
  }

  String _resolveSpecialty(Map<String, dynamic> raw) {
    final direct = (raw['specialty'] ?? raw['especialidad'] ?? '')
        .toString()
        .trim();
    if (direct.isNotEmpty) return direct;

    final appointment = raw['appointmentId'] ?? raw['citaId'];
    if (appointment is Map) {
      final appointmentSpecialty =
          (appointment['specialty'] ?? appointment['especialidad'] ?? '')
              .toString()
              .trim();
      if (appointmentSpecialty.isNotEmpty) return appointmentSpecialty;
    }

    final doctor = raw['practitionerId'] ?? raw['profesionalId'];
    if (doctor is Map) {
      final specialties = doctor['specialties'] ?? doctor['especialidades'];
      if (specialties is List && specialties.isNotEmpty) {
        final first = specialties.first.toString().trim();
        if (first.isNotEmpty) return first;
      }
    }

    return 'Consulta Médica';
  }

  DateTime _parseDate(String rawDate) {
    return DateTime.tryParse(rawDate) ?? DateTime.now();
  }

  String _formatDisplayDate(String rawDate) {
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return rawDate;
    final day = parsed.day.toString().padLeft(2, '0');
    final month = parsed.month.toString().padLeft(2, '0');
    return '$day/$month/${parsed.year}';
  }
}
