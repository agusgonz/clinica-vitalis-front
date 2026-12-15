import 'package:clinica_vitalis_app/domain/models/medical_problem.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MedicalProblem', () {
    test('MedicalProblemCategory retorna labels en español y valores Swagger exactos', () {
      expect(MedicalProblemCategory.acute.label, equals('Agudo'));
      expect(MedicalProblemCategory.chronic.label, equals('Crónico'));
      expect(MedicalProblemCategory.history.label, equals('Antecedente'));

      expect(MedicalProblemCategory.acute.apiValue, equals('acute'));
      expect(MedicalProblemCategory.chronic.apiValue, equals('chronic'));
      expect(MedicalProblemCategory.history.apiValue, equals('history'));

      expect(
        MedicalProblemCategory.fromApi(' ACUTE '),
        equals(MedicalProblemCategory.acute),
      );
      expect(
        MedicalProblemCategory.fromApi('chronic'),
        equals(MedicalProblemCategory.chronic),
      );
      expect(
        MedicalProblemCategory.fromApi('history'),
        equals(MedicalProblemCategory.history),
      );
    });

    test('MedicalProblem almacena sus atributos correctamente', () {
      final diagDate = DateTime(2025, 4, 15);
      final problem = MedicalProblem(
        id: 'prob_01',
        patientId: 'pac_123',
        title: 'Hipertensión Arterial Primaria',
        category: MedicalProblemCategory.chronic,
        diagnosisDate: diagDate,
        isActive: true,
        encounterId: 'enc_001',
      );

      expect(problem.id, equals('prob_01'));
      expect(problem.patientId, equals('pac_123'));
      expect(problem.title, equals('Hipertensión Arterial Primaria'));
      expect(problem.category, equals(MedicalProblemCategory.chronic));
      expect(problem.diagnosisDate, equals(diagDate));
      expect(problem.isActive, isTrue);
      expect(problem.encounterId, equals('enc_001'));
    });
  });
}
