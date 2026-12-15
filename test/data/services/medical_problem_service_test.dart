import 'package:clinica_vitalis_app/data/services/medical_problem_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MedicalProblemService', () {
    late MedicalProblemService service;

    setUp(() {
      service = const MedicalProblemService();
    });

    test(
      'getProblems retorna lista de problemas crónicos, agudos y antecedentes',
      () async {
        final problems = await service.getProblems();

        expect(problems, isNotEmpty);
        expect(problems.length, greaterThanOrEqualTo(3));

        expect(problems[0]['id'], equals('prob_1'));
        expect(problems[0]['title'], equals('Hipertensión Arterial Primaria'));
        expect(problems[0]['category'], equals('chronic'));
        expect(problems[0]['is_active'], isTrue);

        expect(problems[1]['category'], equals('acute'));
        expect(problems[2]['category'], equals('history'));
      },
    );

    test(
      'getProblems soporta filtros por category e isActive en mock',
      () async {
        final activeAcute = await service.getProblems(
          patientId: 'pac_123',
          category: 'acute',
          isActive: true,
        );
        expect(activeAcute, hasLength(1));
        expect(activeAcute.single['id'], equals('prob_2'));

        final inactive = await service.getProblems(isActive: false);
        expect(inactive, hasLength(1));
        expect(inactive.single['id'], equals('prob_3'));
      },
    );
  });
}
