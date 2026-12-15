import '../../domain/models/medical_problem.dart';

abstract interface class IMedicalProblemService {
  /// Returns raw medical problem records for [patientId] (or the authenticated patient),
  /// optionally filtered by [category] (`acute` | `chronic` | `history`) and [isActive].
  Future<List<Map<String, dynamic>>> getProblems({
    String? patientId,
    String? category,
    bool? isActive,
  });

  /// Creates a new medical problem.
  Future<Map<String, dynamic>> createProblem({
    required Map<String, dynamic> problemData,
  });
}

/// Stateless in-memory mock implementation of [IMedicalProblemService].
class MedicalProblemService implements IMedicalProblemService {
  const MedicalProblemService();

  @override
  Future<List<Map<String, dynamic>>> getProblems({
    String? patientId,
    String? category,
    bool? isActive,
  }) async {
    await Future.delayed(const Duration(milliseconds: 300));
    final seed = [
      {
        'id': 'prob_1',
        'patient_id': 'pac_123',
        'title': 'Hipertensión Arterial Primaria',
        'category': 'chronic',
        'diagnosis_date': '2024-05-10T09:00:00.000Z',
        'is_active': true,
        'encounter_id': 'enc_001',
      },
      {
        'id': 'prob_2',
        'patient_id': 'pac_123',
        'title': 'Rinitis Alérgica Estacional',
        'category': 'acute',
        'diagnosis_date': '2026-06-15T14:30:00.000Z',
        'is_active': true,
        'encounter_id': 'enc_002',
      },
      {
        'id': 'prob_3',
        'patient_id': 'pac_123',
        'title': 'Fractura de Clavícula Izquierda',
        'category': 'history',
        'diagnosis_date': '2022-11-04T18:00:00.000Z',
        'is_active': false,
        'encounter_id': null,
      },
    ];

    final normalizedCategory = category != null && category.trim().isNotEmpty
        ? MedicalProblemCategory.fromApi(category).apiValue
        : null;

    return seed.where((item) {
      if (normalizedCategory != null &&
          item['category'] != normalizedCategory) {
        return false;
      }
      if (isActive != null && item['is_active'] != isActive) {
        return false;
      }
      return true;
    }).toList();
  }

  @override
  Future<Map<String, dynamic>> createProblem({
    required Map<String, dynamic> problemData,
  }) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return {
      ...problemData,
      'id': 'prob_${DateTime.now().microsecondsSinceEpoch}',
      'diagnosis_date': DateTime.now().toIso8601String(),
      'is_active': true,
    };
  }
}
