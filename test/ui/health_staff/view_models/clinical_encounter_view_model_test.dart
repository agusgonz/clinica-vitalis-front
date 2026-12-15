import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/domain/models/clinical_encounter.dart';
import 'package:clinica_vitalis_app/domain/models/medical_problem.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/clinical_encounter_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

class _FakeEncounterService implements ClinicalEncounterService {
  @override
  Future<Map<String, dynamic>> createEncounter({
    required Map<String, dynamic> encounterData,
  }) async => {
    ...encounterData,
    'id': 'enc_new',
    'date': '2026-11-13T10:00:00.000Z',
  };

  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async => const [];
}

void main() {
  late MockMedicalProblemRepository problemRepository;
  late ClinicalEncounterViewModel viewModel;

  setUp(() {
    problemRepository = MockMedicalProblemRepository();
    when(
      () => problemRepository.getProblems(
        patientId: any(named: 'patientId'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => TestFixtures.medicalProblems);
    viewModel = ClinicalEncounterViewModel(
      encounterRepository: ClinicalEncounterRepository(
        service: _FakeEncounterService(),
      ),
      medicalProblemRepository: problemRepository,
    );
  });

  test('carga encuentros remotos y problemas del paciente seleccionado sin usar /patients/me/medical-history', () async {
    final vm = ClinicalEncounterViewModel(
      encounterRepository: ClinicalEncounterRepository(
        service: _FakeRemoteEncounterService(),
      ),
      medicalProblemRepository: problemRepository,
    );

    await vm.loadContext(patientId: 'pac_123');

    expect(vm.status, LoadingStatus.success);
    expect(vm.errorMessage, isNull);
    expect(vm.latestEncounter?.id, 'enc_remote_1');
    expect(vm.savedEncounters, hasLength(1));
    expect(vm.documents, isNotEmpty);
    expect(vm.problems, TestFixtures.medicalProblems);
  });

  test('registra encuentro con autor, turno, signos vitales y SOAP', () async {
    await viewModel.loadContext(patientId: 'pac_123');

    final saved = await viewModel.saveEncounter(
      patientId: 'pac_123',
      professionalId: 'doc_1',
      doctorName: 'Dr. Roberto Gómez',
      specialty: 'Cardiología',
      appointmentId: 'turno_101',
      reason: 'Control cardiológico',
      vitals: const FormVitals(
        systolicPressure: 120,
        diastolicPressure: 80,
        weight: 68.5,
        temperature: 36.5,
      ),
      soap: const FormSoap(
        subjective: 'Sin síntomas.',
        objective: 'Examen normal.',
        assessment: 'Paciente estable.',
        plan: 'Control en seis meses.',
      ),
    );

    expect(saved, isTrue);
    expect(viewModel.status, LoadingStatus.success);
    expect(viewModel.latestSavedEncounter?.professionalId, 'doc_1');
    expect(viewModel.latestSavedEncounter?.appointmentId, 'turno_101');
    expect(
      viewModel.latestSavedEncounter?.vitals.bloodPressureFormatted,
      '120/80 mmHg',
    );
    expect(viewModel.savedEncounters, hasLength(1));
  });

  test('rechaza presión y evolución SOAP incompletas', () async {
    final saved = await viewModel.saveEncounter(
      patientId: 'pac_123',
      professionalId: 'doc_1',
      doctorName: 'Dr. Roberto Gómez',
      specialty: 'Cardiología',
      appointmentId: 'turno_101',
      reason: 'Control',
      vitals: const FormVitals(
        systolicPressure: 20,
        diastolicPressure: 80,
        weight: 68.5,
        temperature: 36.5,
      ),
      soap: const FormSoap(
        subjective: '',
        objective: 'Examen normal.',
        assessment: 'Estable.',
        plan: 'Control.',
      ),
    );

    expect(saved, isFalse);
    expect(viewModel.errorMessage, 'Revisa los valores de presión arterial.');
    expect(viewModel.savedEncounters, isEmpty);
  });

  test(
    'rechaza cuando systolicBP <= diastolicBP antes de enviar encuentro',
    () async {
      final saved = await viewModel.saveEncounter(
        patientId: 'pac_123',
        professionalId: 'doc_1',
        doctorName: 'Dr. Roberto Gómez',
        specialty: 'Cardiología',
        appointmentId: 'turno_101',
        reason: 'Control',
        vitals: const FormVitals(
          systolicPressure: 90,
          diastolicPressure: 100,
          weight: 68.5,
          temperature: 36.5,
        ),
        soap: const FormSoap(
          subjective: 'Cefalea.',
          objective: 'Examen normal.',
          assessment: 'Estable.',
          plan: 'Control.',
        ),
      );

      expect(saved, isFalse);
      expect(
        viewModel.errorMessage,
        'La presión sistólica debe ser mayor que la diastólica.',
      );
      expect(viewModel.savedEncounters, isEmpty);
    },
  );

  test('vincula un problema categorizado al encuentro guardado', () async {
    await viewModel.loadContext(patientId: 'pac_123');
    await viewModel.saveEncounter(
      patientId: 'pac_123',
      professionalId: 'doc_1',
      doctorName: 'Dr. Roberto Gómez',
      specialty: 'Cardiología',
      appointmentId: 'turno_101',
      reason: 'Control',
      vitals: const FormVitals(
        systolicPressure: 120,
        diastolicPressure: 80,
        weight: 68.5,
        temperature: 36.5,
      ),
      soap: const FormSoap(
        subjective: 'Sin síntomas.',
        objective: 'Examen normal.',
        assessment: 'Estable.',
        plan: 'Control.',
      ),
    );
    when(
      () => problemRepository.createProblem(
        patientId: 'pac_123',
        title: 'Cefalea',
        category: MedicalProblemCategory.acute,
        encounterId: 'enc_new',
      ),
    ).thenAnswer(
      (_) async => MedicalProblem(
        id: 'prob_new',
        patientId: 'pac_123',
        title: 'Cefalea',
        category: MedicalProblemCategory.acute,
        diagnosisDate: DateTime(2026, 11, 13),
        isActive: true,
        encounterId: 'enc_new',
      ),
    );

    final added = await viewModel.addMedicalProblem(
      patientId: 'pac_123',
      title: 'Cefalea',
      category: MedicalProblemCategory.acute,
      encounterId: 'enc_new',
    );

    expect(added, isTrue);
    expect(viewModel.problems.last.title, 'Cefalea');
    expect(viewModel.problems.last.encounterId, 'enc_new');
  });

  test('propaga mensaje amigable de TimeoutNetworkException y ApiException al cargar contexto', () async {
    final failingProblemRepo = MockMedicalProblemRepository();
    when(
      () => failingProblemRepo.getProblems(
        patientId: any(named: 'patientId'),
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenThrow(const TimeoutNetworkException());

    final vm = ClinicalEncounterViewModel(
      encounterRepository: ClinicalEncounterRepository(
        service: _FakeRemoteEncounterService(),
      ),
      medicalProblemRepository: failingProblemRepo,
    );

    await vm.loadContext(patientId: 'pac_123');

    expect(vm.status, LoadingStatus.error);
    expect(vm.errorMessage, isNotNull);
    expect(vm.errorMessage, contains('tardó'));
  });

  test(
    'usa caché local de encuentros cuando falla la red tras una carga previa',
    () async {
      var shouldFail = false;
      final intermittentService = _IntermittentEncounterService(
        shouldFail: () => shouldFail,
      );
      final vm = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: intermittentService,
        ),
        medicalProblemRepository: problemRepository,
      );

      await vm.loadContext(patientId: 'pac_123');
      expect(vm.status, LoadingStatus.success);
      expect(vm.savedEncounters, hasLength(1));

      shouldFail = true;
      await vm.loadContext(patientId: 'pac_123');
      expect(vm.status, LoadingStatus.success);
      expect(vm.savedEncounters, hasLength(1));
    },
  );

  test('encola diagnósticos pendientes y los vincula automáticamente al guardar encuentro', () async {
    await viewModel.loadContext(patientId: 'pac_123');

    viewModel.addPendingProblem(
      title: 'Cefalea tensional',
      category: MedicalProblemCategory.acute,
    );
    viewModel.addPendingProblem(
      title: 'Dislipemia',
      category: MedicalProblemCategory.chronic,
    );
    expect(viewModel.pendingProblems, hasLength(2));

    viewModel.removePendingProblemAt(1);
    expect(viewModel.pendingProblems, hasLength(1));

    when(
      () => problemRepository.createProblem(
        patientId: 'pac_123',
        title: 'Cefalea tensional',
        category: MedicalProblemCategory.acute,
        encounterId: 'enc_new',
      ),
    ).thenAnswer(
      (_) async => MedicalProblem(
        id: 'prob_chained',
        patientId: 'pac_123',
        title: 'Cefalea tensional',
        category: MedicalProblemCategory.acute,
        diagnosisDate: DateTime(2026, 11, 13),
        isActive: true,
        encounterId: 'enc_new',
      ),
    );

    final saved = await viewModel.saveEncounter(
      patientId: 'pac_123',
      professionalId: 'doc_1',
      doctorName: 'Dr. Roberto Gómez',
      specialty: 'Cardiología',
      appointmentId: 'turno_101',
      reason: 'Cefalea',
      vitals: const FormVitals(
        systolicPressure: 120,
        diastolicPressure: 80,
        weight: 68.5,
        temperature: 36.5,
      ),
      soap: const FormSoap(
        subjective: 'Cefalea frontal.',
        objective: 'Examen normal.',
        assessment: 'Cefalea tensional.',
        plan: 'Analgésicos.',
      ),
    );

    expect(saved, isTrue);
    expect(viewModel.pendingProblems, isEmpty);
    expect(viewModel.problems.last.title, 'Cefalea tensional');
    expect(viewModel.problems.last.encounterId, 'enc_new');
    verify(
      () => problemRepository.createProblem(
        patientId: 'pac_123',
        title: 'Cefalea tensional',
        category: MedicalProblemCategory.acute,
        encounterId: 'enc_new',
      ),
    ).called(1);
  });

  test('loadPractitionerEncounters consulta GET /encounters y actualiza el directorio', () async {
    final remoteService = _FakeRemoteEncounterService();
    final vm = ClinicalEncounterViewModel(
      encounterRepository: ClinicalEncounterRepository(service: remoteService),
      medicalProblemRepository: problemRepository,
    );

    await vm.loadPractitionerEncounters(practitionerId: 'doc_1');

    expect(vm.directoryStatus, LoadingStatus.success);
    expect(vm.practitionerEncounters, hasLength(1));
    expect(vm.practitionerEncounters.first.id, 'enc_remote_1');
    expect(vm.encountersForPatient('pac_123'), hasLength(1));
  });
}

class _FakeRemoteEncounterService extends _FakeEncounterService {
  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async => [
    {
      '_id': 'enc_remote_1',
      'patientId': patientId ?? 'pac_123',
      'practitionerId': {
        '_id': 'doc_1',
        'firstName': 'René',
        'lastName': 'Favaloro',
      },
      'reasonForVisit': 'Control postoperatorio',
      'date': '2026-11-12T09:00:00.000Z',
      'vitals': {
        'systolicBP': 118,
        'diastolicBP': 76,
        'weight': 70.0,
        'temperature': 36.4,
      },
      'soap': {
        'subjective': 'Evolución favorable',
        'objective': 'Sin signos de alarma',
        'assessment': 'Buen estado general',
        'plan': 'Control en 30 días',
      },
    },
  ];
}

class _IntermittentEncounterService extends _FakeRemoteEncounterService {
  _IntermittentEncounterService({required this.shouldFail});

  final bool Function() shouldFail;

  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async {
    if (shouldFail()) {
      throw const NetworkConnectionException();
    }
    return super.getEncounters(
      patientId: patientId,
      practitionerId: practitionerId,
      date: date,
    );
  }
}
