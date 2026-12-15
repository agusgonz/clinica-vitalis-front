import '../../core/platform/app_capabilities.dart';
import '../../domain/models/medical_problem.dart';
import '../services/medical_problem_service.dart';

/// Repository acting as the single source of truth for patient medical problems.
class MedicalProblemRepository {
  MedicalProblemRepository({
    required IMedicalProblemService service,
    AppCapabilities? capabilities,
  }) : _service = service,
       _capabilities = capabilities;

  final IMedicalProblemService _service;
  final AppCapabilities? _capabilities;
  final Map<String, List<MedicalProblem>> _cacheByPatient = {};

  /// Fetches medical problems from memory cache or the backing service.
  Future<List<MedicalProblem>> getProblems({
    String? patientId,
    MedicalProblemCategory? category,
    bool? isActive,
    bool forceRefresh = false,
  }) async {
    final cleanPatientId = patientId?.trim() ?? '';
    final cacheKey =
        '$cleanPatientId|${category?.apiValue ?? ''}|${isActive ?? ''}';
    final cached = _cacheByPatient[cacheKey];
    if (cached != null &&
        (!forceRefresh ||
            (_capabilities != null &&
                !await _capabilities.isNetworkConnectivityAvailable))) {
      return cached;
    }

    try {
      final raw = await _service.getProblems(
        patientId: cleanPatientId.isEmpty ? null : cleanPatientId,
        category: category?.apiValue,
        isActive: isActive,
      );
      final problems = raw.map((item) {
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
          patientId: _extractId(
            item['patientId'] ?? item['pacienteId'] ?? item['patient_id'],
          ),
          title: (item['title'] ?? item['titulo'] ?? '').toString(),
          category: category,
          diagnosisDate: DateTime.tryParse(rawDate) ?? DateTime.now(),
          isActive:
              (item['isActive'] ?? item['activo'] ?? item['is_active'])
                  as bool? ??
              true,
          encounterId: _extractNullableId(
            item['encounterId'] ?? item['encuentroId'] ?? item['encounter_id'],
          ),
        );
      }).toList();

      _cacheByPatient[cacheKey] = problems;
      return problems;
    } catch (_) {
      if (cached != null) {
        return cached;
      }
      rethrow;
    }
  }

  Future<MedicalProblem> createProblem({
    required String patientId,
    required String title,
    required MedicalProblemCategory category,
    required String encounterId,
  }) async {
    final raw = await _service.createProblem(
      problemData: {
        'patientId': patientId,
        'title': title.trim(),
        'category': category.apiValue,
        'encounterId': encounterId,
      },
    );
    final rawDate =
        (raw['diagnosisDate'] ??
                raw['fechaDiagnostico'] ??
                raw['diagnosis_date'] ??
                raw['createdAt'] ??
                '')
            .toString();
    final problem = MedicalProblem(
      id: (raw['_id'] ?? raw['id'] ?? '').toString(),
      patientId: _extractId(
        raw['patientId'] ?? raw['pacienteId'] ?? raw['patient_id'],
      ),
      title: (raw['title'] ?? raw['titulo'] ?? '').toString(),
      category: category,
      diagnosisDate: DateTime.tryParse(rawDate) ?? DateTime.now(),
      isActive:
          (raw['isActive'] ?? raw['activo'] ?? raw['is_active']) as bool? ??
          true,
      encounterId: _extractNullableId(
        raw['encounterId'] ?? raw['encuentroId'] ?? raw['encounter_id'],
      ),
    );
    for (final key in ['||', '$patientId||']) {
      final existing = _cacheByPatient[key];
      if (existing != null) {
        _cacheByPatient[key] = [...existing, problem];
      }
    }
    return problem;
  }

  /// Clears all cached medical problems.
  void clearCache() {
    _cacheByPatient.clear();
  }

  String _extractId(dynamic rawValue) {
    if (rawValue is Map) {
      return (rawValue['_id'] ?? rawValue['id'] ?? '').toString();
    }
    return rawValue?.toString() ?? '';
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
}
