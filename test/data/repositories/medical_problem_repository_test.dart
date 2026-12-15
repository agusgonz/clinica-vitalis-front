import 'package:clinica_vitalis_app/data/repositories/medical_problem_repository.dart';
import 'package:clinica_vitalis_app/domain/models/medical_problem.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  group('MedicalProblemRepository', () {
    late MockMedicalProblemService mockService;
    late MedicalProblemRepository repository;

    final rawProblems = [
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
        'encounter_id': null,
      },
      {
        'id': 'prob_3',
        'patient_id': 'pac_123',
        'title': 'Fractura Clavícula',
        'category': 'history',
        'diagnosis_date': '2022-11-04T18:00:00.000Z',
        'is_active': false,
        'encounter_id': null,
      },
      {
        'id': 'prob_4',
        'patient_id': 'pac_123',
        'title': 'Condición Desconocida',
        'category': 'other_unknown',
        'diagnosis_date': '2023-01-01T00:00:00.000Z',
        'is_active': true,
      },
    ];

    setUp(() {
      mockService = MockMedicalProblemService();
      repository = MedicalProblemRepository(service: mockService);
    });

    test('mapea correctamente las categorías y atributos a entidades MedicalProblem', () async {
      when(() => mockService.getProblems())
          .thenAnswer((_) async => rawProblems);

      final problems = await repository.getProblems();

      expect(problems, hasLength(4));
      expect(problems[0].id, equals('prob_1'));
      expect(problems[0].title, equals('Hipertensión Arterial Primaria'));
      expect(problems[0].category, equals(MedicalProblemCategory.chronic));
      expect(problems[0].isActive, isTrue);

      expect(problems[1].category, equals(MedicalProblemCategory.acute));
      expect(problems[2].category, equals(MedicalProblemCategory.history));
      expect(problems[2].isActive, isFalse);
      expect(
        problems[3].category,
        equals(MedicalProblemCategory.chronic),
      ); // Fallback
    });

    test(
      'utiliza la caché en llamadas subsecuentes sin re-invocar el servicio',
      () async {
        when(() => mockService.getProblems())
            .thenAnswer((_) async => rawProblems);

        final first = await repository.getProblems();
        final second = await repository.getProblems();

        expect(identical(first, second), isTrue);
        verify(() => mockService.getProblems()).called(1);
      },
    );

    test(
      'forceRefresh: true invalida la caché y vuelve a llamar al servicio',
      () async {
        when(() => mockService.getProblems())
            .thenAnswer((_) async => rawProblems);

        await repository.getProblems();
        await repository.getProblems(forceRefresh: true);

        verify(() => mockService.getProblems()).called(2);
      },
    );

    test('propaga excepciones del servicio', () async {
      when(() => mockService.getProblems())
          .thenThrow(Exception('Error de conexión'));

      expect(() => repository.getProblems(), throwsException);
    });

    test(
      'maps Spanish backend keys and categories (agudo, cronico, antecedente)',
      () async {
        when(() => mockService.getProblems()).thenAnswer(
          (_) async => [
            {
              '_id': 'prob_es_1',
              'pacienteId': 'pac_1',
              'titulo': 'Hipertensión Arterial',
              'categoria': 'cronico',
              'fechaDiagnostico': '2025-02-10T00:00:00.000Z',
              'activo': true,
              'encuentroId': {'_id': 'enc_1'},
            },
            {
              '_id': 'prob_es_2',
              'pacienteId': 'pac_1',
              'titulo': 'Faringitis Aguda',
              'categoria': 'agudo',
              'fechaDiagnostico': '2026-08-01T00:00:00.000Z',
              'activo': true,
              'encuentroId': 'enc_2',
            },
            {
              '_id': 'prob_es_3',
              'pacienteId': 'pac_1',
              'titulo': 'Apendicectomía',
              'categoria': 'antecedente',
              'fechaDiagnostico': '2018-04-20T00:00:00.000Z',
              'activo': false,
              'encuentroId': null,
            },
          ],
        );

        final problems = await repository.getProblems();

        expect(problems, hasLength(3));
        expect(problems[0].id, equals('prob_es_1'));
        expect(problems[0].patientId, equals('pac_1'));
        expect(problems[0].category, equals(MedicalProblemCategory.chronic));
        expect(problems[0].encounterId, equals('enc_1'));
        expect(problems[1].category, equals(MedicalProblemCategory.acute));
        expect(problems[1].encounterId, equals('enc_2'));
        expect(problems[2].category, equals(MedicalProblemCategory.history));
        expect(problems[2].isActive, isFalse);

        repository.clearCache();
        await repository.getProblems();
        verify(() => mockService.getProblems()).called(2);
      },
    );

    test(
      'maps English backend keys and categories (acute, chronic, history)',
      () async {
        when(() => mockService.getProblems()).thenAnswer(
          (_) async => [
            {
              '_id': 'prob_en_1',
              'patientId': 'pat_1',
              'title': 'Hipertensión Arterial',
              'category': 'chronic',
              'diagnosisDate': '2025-02-10T00:00:00.000Z',
              'isActive': true,
              'encounterId': {'_id': 'enc_1'},
            },
            {
              '_id': 'prob_en_2',
              'patientId': 'pat_1',
              'title': 'Faringitis Aguda',
              'category': 'acute',
              'diagnosisDate': '2026-08-01T00:00:00.000Z',
              'isActive': true,
              'encounterId': 'enc_2',
            },
            {
              '_id': 'prob_en_3',
              'patientId': 'pat_1',
              'title': 'Apendicectomía',
              'category': 'history',
              'diagnosisDate': '2018-04-20T00:00:00.000Z',
              'isActive': false,
              'encounterId': null,
            },
          ],
        );

        final problems = await repository.getProblems();

        expect(problems, hasLength(3));
        expect(problems[0].id, equals('prob_en_1'));
        expect(problems[0].patientId, equals('pat_1'));
        expect(problems[0].category, equals(MedicalProblemCategory.chronic));
        expect(problems[0].encounterId, equals('enc_1'));
        expect(problems[1].category, equals(MedicalProblemCategory.acute));
        expect(problems[1].encounterId, equals('enc_2'));
        expect(problems[2].category, equals(MedicalProblemCategory.history));
        expect(problems[2].isActive, isFalse);
      },
    );

    test('sirve problemas médicos desde la caché en memoria cuando falla el servicio', () async {
      when(() => mockService.getProblems())
          .thenAnswer((_) async => rawProblems);

      await repository.getProblems();

      when(() => mockService.getProblems())
          .thenThrow(Exception('Error de red'));

      final problems = await repository.getProblems(forceRefresh: true);
      expect(problems, hasLength(4));
      expect(problems[0].id, equals('prob_1'));
    });

    test('getProblems reenvia category e isActive al servicio', () async {
      when(
        () => mockService.getProblems(
          patientId: 'pac_1',
          category: 'acute',
          isActive: true,
        ),
      ).thenAnswer(
        (_) async => [
          {
            '_id': 'prob_f1',
            'patientId': 'pac_1',
            'title': 'Otitis',
            'category': 'acute',
            'isActive': true,
          },
        ],
      );

      final filtered = await repository.getProblems(
        patientId: 'pac_1',
        category: MedicalProblemCategory.acute,
        isActive: true,
      );

      expect(filtered, hasLength(1));
      expect(filtered.single.category, equals(MedicalProblemCategory.acute));
      verify(
        () => mockService.getProblems(
          patientId: 'pac_1',
          category: 'acute',
          isActive: true,
        ),
      ).called(1);
    });
  });
}
