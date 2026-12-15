import 'dart:async';

import 'package:clinica_vitalis_app/data/repositories/appointment_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/services/appointment_service.dart';
import 'package:clinica_vitalis_app/data/services/clinical_draft_storage.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/domain/models/clinical_encounter.dart';
import 'package:clinica_vitalis_app/ui/appointments/view_models/appointment_view_model.dart';
import 'package:clinica_vitalis_app/ui/appointments/widgets/appointment_modal.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/clinical_encounter_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/widgets/clinical_encounter_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/mocks.dart';

class _FakeEncounterService implements ClinicalEncounterService {
  @override
  Future<Map<String, dynamic>> createEncounter({
    required Map<String, dynamic> encounterData,
  }) async => {
    ...encounterData,
    'id': 'enc_draft_test',
    'date': '2026-11-14T10:00:00.000Z',
  };

  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async => const [];
}

class _FastAppointmentService extends InMemoryAppointmentService {
  Completer<Map<String, dynamic>>? slowCompleter;

  @override
  Future<List<String>> getSpecialties() async => [
    'Cardiología',
    'Dermatología',
  ];

  @override
  Future<List<Map<String, dynamic>>> getAvailableDoctors() async => [
    {
      'id': 'doc_1',
      'name': 'Dr. Roberto Gómez',
      'matricula': 'MN 145892',
      'specialty': 'Cardiología',
      'specialties': ['Cardiología'],
      'branch': 'Sede Central',
      'photo_url': '',
      'is_active': true,
    },
  ];

  @override
  Future<List<Map<String, dynamic>>> getDoctorSchedules({
    String? doctorId,
  }) async => [];

  @override
  Future<Map<String, dynamic>> saveDoctorSchedule({
    required Map<String, dynamic> scheduleData,
  }) async => {};

  @override
  Future<List<Map<String, dynamic>>> getAvailableTimeSlots({
    required String doctorId,
    required String date,
  }) async => [
    {'start_time': '10:00', 'end_time': '10:30', 'is_available': true},
  ];

  @override
  Future<List<Map<String, dynamic>>> getScheduledAppointments() async => [];

  @override
  Future<Map<String, dynamic>> createAppointment({
    required Map<String, dynamic> appointmentData,
  }) async {
    if (slowCompleter != null) {
      return await slowCompleter!.future;
    }
    return {
      ...appointmentData,
      'id': 'apt_test_created',
      'status': 'confirmed',
    };
  }

  @override
  Future<Map<String, dynamic>> cancelAppointment({
    required String appointmentId,
    String? cancellationReason,
  }) async => {'id': appointmentId, 'status': 'cancelled'};
}

void main() {
  group(
    'Draft Storage & AppLifecycleListener (State, Lifecycle & Long Loads)',
    () {
      late InMemoryClinicalDraftStorage draftStorage;
      late ClinicalEncounterRepository encounterRepository;
      late MockMedicalProblemRepository problemRepository;
      late ClinicalEncounterViewModel encounterViewModel;

      setUp(() {
        draftStorage = InMemoryClinicalDraftStorage();
        encounterRepository = ClinicalEncounterRepository(
          service: _FakeEncounterService(),
          draftStorage: draftStorage,
        );
        problemRepository = MockMedicalProblemRepository();

        when(
          () => problemRepository.getProblems(
            patientId: any(named: 'patientId'),
            forceRefresh: any(named: 'forceRefresh'),
          ),
        ).thenAnswer((_) async => []);

        encounterViewModel = ClinicalEncounterViewModel(
          encounterRepository: encounterRepository,
          medicalProblemRepository: problemRepository,
        );
      });

      test(
        'ClinicalEncounterViewModel guarda y recupera borrador preventivo',
        () async {
          const vitals = FormVitals(
            systolicPressure: 130,
            diastolicPressure: 85,
            weight: 72.0,
            temperature: 36.8,
          );
          const soap = FormSoap(
            subjective: 'Dolor de cabeza persistente.',
            objective: 'PA 130/85.',
            assessment: 'Cefalea tensional.',
            plan: 'Paracetamol 500mg.',
          );

          await encounterViewModel.saveDraft(
            appointmentId: 'apt_123',
            patientId: 'pac_456',
            reason: 'Cefalea',
            vitals: vitals,
            soap: soap,
          );

          final loadedDraft = await encounterViewModel.loadDraft('apt_123');
          expect(loadedDraft, isNotNull);
          expect(loadedDraft!.appointmentId, 'apt_123');
          expect(loadedDraft.patientId, 'pac_456');
          expect(loadedDraft.reason, 'Cefalea');
          expect(loadedDraft.vitals.systolicPressure, 130);
          expect(loadedDraft.soap.subjective, 'Dolor de cabeza persistente.');

          await encounterViewModel.clearDraft('apt_123');
          final cleared = await encounterViewModel.loadDraft('apt_123');
          expect(cleared, isNull);
        },
      );

      testWidgets(
        'ClinicalEncounterScreen guarda borrador al ocultarse la app (onHide / hidden)',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(500, 1000));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final appointment = TestFixtures.upcomingAppointment.copyWith(
            id: 'apt_onhide_1',
            reason: 'Control anual',
          );

          await tester.pumpWidget(
            MaterialApp(
              home: ClinicalEncounterScreen(
                viewModel: encounterViewModel,
                appointment: appointment,
                patient: TestFixtures.patient,
                doctorId: 'doc_1',
                doctorName: 'Dr. Roberto Gómez',
                specialty: 'Cardiología',
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Update the consultation reason on screen (labelText: 'Motivo principal')
          await tester.enterText(
            find.widgetWithText(TextFormField, 'Motivo principal'),
            'Motivo modificado en borrador',
          );
          await tester.pump();

          // Simulate app lifecycle transition to hidden / inactive
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.hidden,
          );
          await tester.pumpAndSettle();

          final saved = await encounterViewModel.loadDraft('apt_onhide_1');
          expect(saved, isNotNull);
          expect(saved!.reason, 'Motivo modificado en borrador');
        },
      );

      testWidgets('AppointmentModal guarda y recupera borrador de reserva', (
        tester,
      ) async {
        final fastService = _FastAppointmentService();
        final appointmentRepo = AppointmentRepository(
          service: fastService,
          draftStorage: draftStorage,
        );
        final appointmentVM = AppointmentViewModel(repository: appointmentRepo);
        await appointmentVM.load();

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: AppointmentModal(viewModel: appointmentVM)),
          ),
        );
        await tester.pump();

        // Simulate app transition to hidden
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
        await tester.pump();

        final draft = await appointmentRepo.loadBookingDraft();
        expect(draft, isNotNull);
        expect(draft!.selectedDate, appointmentVM.formattedSelectedDate);
      });

      test(
        'Previene doble envío (double-submit) en llamadas simultáneas',
        () async {
          final fastService = _FastAppointmentService();
          final completer = Completer<Map<String, dynamic>>();
          fastService.slowCompleter = completer;

          final appointmentRepo = AppointmentRepository(
            service: fastService,
            draftStorage: draftStorage,
          );
          final appointmentVM = AppointmentViewModel(
            repository: appointmentRepo,
          );
          await appointmentVM.load();

          // First confirmAppointment (blocked by completer)
          final firstFuture = appointmentVM.confirmAppointment();
          expect(appointmentVM.bookingStatus, LoadingStatus.loading);

          // Second immediate confirmAppointment while the first is in progress
          final second = await appointmentVM.confirmAppointment();
          expect(second, isFalse);

          // Unblock the first future
          completer.complete({'id': 'apt_test_created', 'status': 'confirmed'});
          final firstResult = await firstFuture;
          expect(firstResult, isTrue);
          expect(appointmentVM.bookingStatus, LoadingStatus.success);
        },
      );
    },
  );
}
