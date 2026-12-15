import 'dart:convert';

import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/services/clinical_draft_storage.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/clinical_encounter_view_model.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/fake_background_task_service.dart';
import '../../helpers/mocks.dart';

class MockClinicalEncounterService extends Mock
    implements ClinicalEncounterService {}

class MockClinicalDraftStorage extends Mock implements ClinicalDraftStorage {}

void main() {
  group('Estrategia de Doble Red & AppLifecycleListener (T011)', () {
    testWidgets(
      'onResume / reconcilePendingEncounters sincroniza pendientes y limpia BackgroundTaskService mediante transición real de ciclo de vida',
      (tester) async {
        final mockService = MockClinicalEncounterService();
        final mockDraftStorage = MockClinicalDraftStorage();
        final fakeBackgroundTaskService = FakeBackgroundTaskService();

        final pendingData = {
          'patient_id': 'p99',
          'professional_id': 'doc1',
          'doctor_name': 'Dr. House',
          'specialty': 'Diagnostics',
          'appointment_id': 'apt99',
          'reason': 'Check',
          'vitals': {
            'systolic_pressure': 120,
            'diastolic_pressure': 80,
            'weight': 75.0,
            'temperature': 36.8,
          },
          'soap': {
            'subjective': 'S',
            'objective': 'O',
            'assessment': 'A',
            'plan': 'P',
          },
        };

        when(() => mockDraftStorage.loadDraft('pending_soap_encounter'))
            .thenAnswer((_) async => jsonEncode(pendingData));
        when(() => mockDraftStorage.clearDraft('pending_soap_encounter'))
            .thenAnswer((_) async {});

        when(() => mockService.createEncounter(encounterData: pendingData))
            .thenAnswer(
              (_) async => {
                'id': 'enc_synced_1',
                'patient_id': 'p99',
                'professional_id': 'doc1',
                'appointment_id': 'apt99',
                'doctor_name': 'Dr. House',
                'specialty': 'Diagnostics',
                'reason': 'Check',
                'date': DateTime.now().toIso8601String(),
                'vitals': {
                  'systolic_pressure': 120,
                  'diastolic_pressure': 80,
                  'weight': 75.0,
                  'temperature': 36.8,
                },
                'soap': {
                  'subjective': 'S',
                  'objective': 'O',
                  'assessment': 'A',
                  'plan': 'P',
                },
              },
            );

        await fakeBackgroundTaskService.registerOneOffTask(
          uniqueName: 'sync_soap_123',
          taskName: 'upload_soap_note',
        );
        expect(fakeBackgroundTaskService.oneOffTasks, hasLength(1));

        final repository = ClinicalEncounterRepository(
          service: mockService,
          backgroundTaskService: fakeBackgroundTaskService,
          draftStorage: mockDraftStorage,
        );

        final viewModel = ClinicalEncounterViewModel(
          encounterRepository: repository,
          medicalProblemRepository: MockMedicalProblemRepository(),
        );

        bool resumedCalled = false;
        final lifecycleListener = AppLifecycleListener(
          onResume: () async {
            resumedCalled = true;
            await viewModel.reconcilePendingEncounters();
          },
        );

        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pump();

        expect(resumedCalled, isTrue);
        verify(() => mockService.createEncounter(encounterData: pendingData))
            .called(1);
        verify(() => mockDraftStorage.clearDraft('pending_soap_encounter'))
            .called(1);
        expect(fakeBackgroundTaskService.allTasksCancelled, isTrue);

        lifecycleListener.dispose();
      },
    );
  });
}
