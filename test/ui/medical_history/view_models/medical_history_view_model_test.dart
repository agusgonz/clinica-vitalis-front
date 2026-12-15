import 'package:clinica_vitalis_app/core/services/clinical_event_bus.dart';
import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:clinica_vitalis_app/domain/models/medical_problem.dart';
import 'package:clinica_vitalis_app/domain/models/patient_medical_history.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/medical_history/view_models/medical_history_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('MedicalHistoryViewModel', () {
    late MockMedicalHistoryRepository mockRepository;
    late MedicalHistoryViewModel viewModel;

    setUp(() {
      mockRepository = MockMedicalHistoryRepository();
      viewModel = MedicalHistoryViewModel(repository: mockRepository);
    });

    tearDown(() {
      viewModel.dispose();
    });

    test('inicia en estado loading y con historia clínica vacía', () {
      expect(viewModel.status, equals(LoadingStatus.loading));
      expect(viewModel.encounters, isEmpty);
      expect(viewModel.medicalProblems, isEmpty);
      expect(viewModel.prescriptions, isEmpty);
      expect(viewModel.hasCachedData, isFalse);
    });

    test('load() obtiene consultas, diagnósticos e indicaciones exitosamente y actualiza status a success', () async {
      when(() => mockRepository.getMedicalHistory())
          .thenAnswer((_) async => TestFixtures.medicalHistory);

      final states = <LoadingStatus>[];
      viewModel.addListener(() => states.add(viewModel.status));

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.success));
      expect(states, equals([LoadingStatus.loading, LoadingStatus.success]));
      expect(viewModel.encounters, equals([TestFixtures.encounter]));
      expect(viewModel.medicalProblems, equals(TestFixtures.medicalProblems));
      expect(viewModel.prescriptions, equals(TestFixtures.prescriptions));
      expect(viewModel.hasCachedData, isTrue);
      expect(
        viewModel.findEncounterById('enc_001'),
        equals(TestFixtures.encounter),
      );
      expect(viewModel.findEncounterById('missing'), isNull);
      expect(
        () => viewModel.encounters.add(TestFixtures.encounter),
        throwsUnsupportedError,
      );
    });

    test('filtra diagnósticos por categoría seleccionada', () async {
      when(() => mockRepository.getMedicalHistory())
          .thenAnswer((_) async => TestFixtures.medicalHistory);

      await viewModel.load();
      expect(viewModel.filteredMedicalProblems, hasLength(3));

      viewModel.selectProblemCategory(MedicalProblemCategory.acute);
      expect(viewModel.filteredMedicalProblems, hasLength(1));
      expect(
        viewModel.filteredMedicalProblems.first.title,
        equals('Rinitis Alérgica Estacional'),
      );

      viewModel.selectProblemCategory(null);
      expect(viewModel.filteredMedicalProblems, hasLength(3));
    });

    test('load() cambia status a error cuando el repositorio falla', () async {
      when(() => mockRepository.getMedicalHistory())
          .thenThrow(Exception('Fallo de red'));

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.error));
      expect(viewModel.hasCachedData, isFalse);
    });

    test('E09: load() expone mensaje amigable al expirar timeout', () async {
      final slowVm = MedicalHistoryViewModel(
        repository: mockRepository,
        requestTimeout: const Duration(milliseconds: 15),
      );
      when(() => mockRepository.getMedicalHistory()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return TestFixtures.medicalHistory;
      });

      await slowVm.load();

      expect(slowVm.status, equals(LoadingStatus.error));
      expect(
        slowVm.errorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );
      slowVm.dispose();
    });

    test('reloads silently on ClinicalEncounterCreated, MedicalRecordUpdated, and ExternalSyncRequested', () async {
      final eventBus = ClinicalEventBus();
      final syncedVm = MedicalHistoryViewModel(
        repository: mockRepository,
        eventBus: eventBus,
      );

      final initialHistory = PatientMedicalHistory(
        encounters: [TestFixtures.encounter],
        medicalProblems: const [],
        prescriptions: const [],
      );

      when(
        () => mockRepository.getMedicalHistory(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => initialHistory);

      await syncedVm.load();
      expect(syncedVm.encounters, hasLength(1));
      expect(syncedVm.medicalProblems, isEmpty);

      when(() => mockRepository.getMedicalHistory(forceRefresh: true))
          .thenAnswer((_) async => TestFixtures.medicalHistory);

      eventBus.emit(
        const ClinicalEncounterCreated(
          encounterId: 'enc_1',
          patientId: 'pac_1',
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 25));
      expect(syncedVm.medicalProblems, equals(TestFixtures.medicalProblems));

      eventBus.emit(const MedicalRecordUpdated('pac_1'));
      await Future<void>.delayed(const Duration(milliseconds: 25));

      eventBus.emit(const ExternalSyncRequested(source: 'fcm'));
      await Future<void>.delayed(const Duration(milliseconds: 25));

      verify(() => mockRepository.getMedicalHistory(forceRefresh: true))
          .called(3);

      when(() => mockRepository.getMedicalHistory(forceRefresh: true))
          .thenThrow(Exception('Transient error'));

      await syncedVm.load(forceRefresh: true, silent: true);
      expect(syncedVm.status, equals(LoadingStatus.success));
      expect(syncedVm.encounters, equals([TestFixtures.encounter]));

      syncedVm.dispose();
      await eventBus.dispose();
    });
  });
}
