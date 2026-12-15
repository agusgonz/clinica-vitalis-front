import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/medical_problem.dart';
import 'package:clinica_vitalis_app/domain/models/patient.dart';
import 'package:clinica_vitalis_app/ui/core/view_models/connectivity_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/clinical_encounter_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/health_staff_home_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/widgets/clinical_encounter_screen.dart';
import 'package:clinica_vitalis_app/ui/health_staff/widgets/health_staff_home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_connectivity_service.dart';
import '../../../helpers/mocks.dart';

class _FakeEncounterService implements ClinicalEncounterService {
  _FakeEncounterService({List<Map<String, dynamic>>? initialEncounters})
    : _encounters = List<Map<String, dynamic>>.from(
        initialEncounters ?? const [],
      );

  final List<Map<String, dynamic>> _encounters;

  @override
  Future<Map<String, dynamic>> createEncounter({
    required Map<String, dynamic> encounterData,
  }) async {
    final created = {
      ...encounterData,
      'id': 'enc_test_${_encounters.length + 1}',
      'date': '2026-11-13T10:00:00.000Z',
    };
    _encounters.insert(0, created);
    return created;
  }

  @override
  Future<List<Map<String, dynamic>>> getEncounters({
    String? patientId,
    String? practitionerId,
    String? date,
  }) async => patientId == null
      ? List.unmodifiable(_encounters)
      : _encounters
            .where((item) => item['patientId'] == patientId)
            .toList(growable: false);
}

void main() {
  testWidgets(
    'presenta el dashboard, agenda, filtros y acceso a ficha clínica',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      final problemRepository = MockMedicalProblemRepository();

      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);

      final homeViewModel = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
      );
      final encounterViewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: _FakeEncounterService(),
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: homeViewModel,
            encounterViewModel: encounterViewModel,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Agenda de atención'), findsOneWidget);
      expect(find.text('Hola, Dr. Roberto Gómez'), findsOneWidget);
      expect(find.text('Turnos de hoy'), findsOneWidget);
      expect(find.text('Lista del día'), findsOneWidget);
      expect(
        find.byKey(const Key('view_all_appointments_button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('view_all_appointments_button')));
      await tester.pumpAndSettle();

      expect(find.text('Turnos asignados'), findsOneWidget);
      expect(find.text('María González'), findsAtLeastNWidgets(1));
      expect(find.text('Iniciar consulta'), findsOneWidget);
      expect(find.text('Reservado / Citado'), findsOneWidget);
      expect(find.text('Citado'), findsAtLeastNWidgets(1));
      expect(find.text('Atendido'), findsOneWidget);
      expect(find.text('Cancelado'), findsOneWidget);
      expect(find.text('Pacientes'), findsOneWidget);
    },
  );

  testWidgets(
    'presenta ficha, antecedentes, signos vitales y formulario SOAP',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final problemRepository = MockMedicalProblemRepository();
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);
      final viewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: _FakeEncounterService(),
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ClinicalEncounterScreen(
            viewModel: viewModel,
            appointment: TestFixtures.upcomingAppointment,
            patient: TestFixtures.patient,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Atención · María González'), findsOneWidget);
      expect(find.text('Femenino'), findsOneWidget);
      expect(find.textContaining('años'), findsOneWidget);
      expect(find.text('Motivo de consulta'), findsOneWidget);
      expect(find.text('Signos vitales'), findsOneWidget);
      expect(find.text('Evolución clínica · SOAP'), findsOneWidget);
      expect(find.text('Antecedentes clínicos'), findsOneWidget);
    },
  );

  testWidgets('muestra NavigationRail en ventanas anchas', (tester) async {
    await tester.binding.setSurfaceSize(const Size(900, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final appointmentRepository = MockAppointmentRepository();
    final patientRepository = MockPatientRepository();
    when(() => appointmentRepository.getScheduledAppointments())
        .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
    when(() => patientRepository.getPatients(forceRefresh: false))
        .thenAnswer((_) async => [TestFixtures.patient]);

    await tester.pumpWidget(
      MaterialApp(
        home: HealthStaffHomeScreen(
          viewModel: HealthStaffHomeViewModel(
            appointmentRepository: appointmentRepository,
            patientRepository: patientRepository,
          ),
          encounterViewModel: ClinicalEncounterViewModel(
            encounterRepository: ClinicalEncounterRepository(
              service: _FakeEncounterService(),
            ),
            medicalProblemRepository: MockMedicalProblemRepository(),
          ),
          doctorId: 'doc_1',
          doctorName: 'Dr. Roberto Gómez',
          specialty: 'Cardiología',
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets(
    'ClinicalEncounterScreen simula transiciones de ciclo de vida (resumed, inactive, hidden) para persistir borrador',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final problemRepository = MockMedicalProblemRepository();
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);
      final viewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: _FakeEncounterService(),
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ClinicalEncounterScreen(
            viewModel: viewModel,
            appointment: TestFixtures.upcomingAppointment,
            patient: TestFixtures.patient,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
          ),
        ),
      );
      await tester.pumpAndSettle();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();

      expect(find.text('Atención · María González'), findsOneWidget);
    },
  );

  testWidgets('recarga la agenda del profesional al reanudar la aplicación', (
    tester,
  ) async {
    final appointmentRepository = MockAppointmentRepository();
    final patientRepository = MockPatientRepository();
    when(() => appointmentRepository.getScheduledAppointments())
        .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
    when(
      () => patientRepository.getPatients(
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => [TestFixtures.patient]);

    await tester.pumpWidget(
      MaterialApp(
        home: HealthStaffHomeScreen(
          viewModel: HealthStaffHomeViewModel(
            appointmentRepository: appointmentRepository,
            patientRepository: patientRepository,
          ),
          encounterViewModel: ClinicalEncounterViewModel(
            encounterRepository: ClinicalEncounterRepository(
              service: _FakeEncounterService(),
            ),
            medicalProblemRepository: MockMedicalProblemRepository(),
          ),
          doctorId: 'doc_1',
          doctorName: 'Dr. Roberto Gómez',
          specialty: 'Cardiología',
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    verify(() => patientRepository.getPatients(forceRefresh: true)).called(1);
  });

  testWidgets(
    'permite abrir pacientes registrados cuando la agenda devuelve 403',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(900, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      final problemRepository = MockMedicalProblemRepository();

      when(() => appointmentRepository.getScheduledAppointments())
          .thenThrow(const ForbiddenException());
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: HealthStaffHomeViewModel(
              appointmentRepository: appointmentRepository,
              patientRepository: patientRepository,
            ),
            encounterViewModel: ClinicalEncounterViewModel(
              encounterRepository: ClinicalEncounterRepository(
                service: _FakeEncounterService(),
              ),
              medicalProblemRepository: problemRepository,
            ),
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ver pacientes'), findsOneWidget);

      await tester.tap(find.text('Ver pacientes'));
      await tester.pumpAndSettle();

      expect(find.text('Pacientes registrados'), findsOneWidget);
      expect(find.text('María González'), findsOneWidget);

      await tester.tap(find.byTooltip('Abrir ficha de María González'));
      await tester.pumpAndSettle();

      expect(find.text('Atención · María González'), findsOneWidget);
    },
  );

  testWidgets('muestra NavigationBar en ventanas menores a 600 px', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(480, 900);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final appointmentRepository = MockAppointmentRepository();
    final patientRepository = MockPatientRepository();
    when(() => appointmentRepository.getScheduledAppointments())
        .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
    when(() => patientRepository.getPatients(forceRefresh: false))
        .thenAnswer((_) async => [TestFixtures.patient]);

    await tester.pumpWidget(
      MaterialApp(
        home: HealthStaffHomeScreen(
          viewModel: HealthStaffHomeViewModel(
            appointmentRepository: appointmentRepository,
            patientRepository: patientRepository,
          ),
          encounterViewModel: ClinicalEncounterViewModel(
            encounterRepository: ClinicalEncounterRepository(
              service: _FakeEncounterService(),
            ),
            medicalProblemRepository: MockMedicalProblemRepository(),
          ),
          doctorId: 'doc_1',
          doctorName: 'Dr. Roberto Gómez',
          specialty: 'Cardiología',
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
  });

  testWidgets(
    'E10: muestra OfflineBanner con última sincronización en portal de salud sin conexión',
    (tester) async {
      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(() => appointmentRepository.getLastSyncTime())
          .thenAnswer((_) async => DateTime(2026, 8, 21, 11, 15));

      final fakeConnectivity = FakeConnectivityService(initialOnline: false);
      addTearDown(fakeConnectivity.dispose);
      final connectivityVm = ConnectivityViewModel(
        capabilities: AppCapabilities(connectivityService: fakeConnectivity),
      );
      addTearDown(connectivityVm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: HealthStaffHomeViewModel(
              appointmentRepository: appointmentRepository,
              patientRepository: patientRepository,
            ),
            encounterViewModel: ClinicalEncounterViewModel(
              encounterRepository: ClinicalEncounterRepository(
                service: _FakeEncounterService(),
              ),
              medicalProblemRepository: MockMedicalProblemRepository(),
            ),
            connectivityViewModel: connectivityVm,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_banner')), findsOneWidget);
      expect(find.byKey(const Key('offline_banner_last_sync')), findsOneWidget);
      expect(find.textContaining('Última sincronización:'), findsOneWidget);
    },
  );

  testWidgets(
    'E11: inicia y detiene el monitoreo de conectividad en HealthStaffHomeViewModel',
    (tester) async {
      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(
        () => patientRepository.getPatients(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.patient]);

      final fakeConnectivity = FakeConnectivityService(initialOnline: true);
      addTearDown(fakeConnectivity.dispose);
      final capabilities = AppCapabilities(
        connectivityService: fakeConnectivity,
      );
      final staffVm = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
        capabilities: capabilities,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: staffVm,
            encounterViewModel: ClinicalEncounterViewModel(
              encounterRepository: ClinicalEncounterRepository(
                service: _FakeEncounterService(),
              ),
              medicalProblemRepository: MockMedicalProblemRepository(),
            ),
            appCapabilities: capabilities,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      fakeConnectivity.setConnectivity(false);
      await tester.pump();
      expect(staffVm.hasNetworkConnectivity, isFalse);

      fakeConnectivity.setConnectivity(true);
      await tester.pumpAndSettle();
      expect(staffVm.hasNetworkConnectivity, isTrue);
      verify(() => patientRepository.getPatients(forceRefresh: true)).called(1);

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      fakeConnectivity.setConnectivity(false);
      await tester.pump();
      expect(staffVm.hasNetworkConnectivity, isTrue);
    },
  );

  testWidgets(
    'D08: filtra por estados reales (Todos, Reservado / Citado, Atendido, Cancelado) y marca Atendido al registrar encuentro',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      final problemRepository = MockMedicalProblemRepository();

      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(
        () => patientRepository.getPatients(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.patient]);
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);

      final homeViewModel = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
      );
      final encounterViewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: _FakeEncounterService(),
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: homeViewModel,
            encounterViewModel: encounterViewModel,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      homeViewModel.setDateFilter(null);
      homeViewModel.updateAppointmentStatus(
        TestFixtures.upcomingAppointment,
        HealthAppointmentStatus.waiting,
      );
      await tester.pump();

      await tester.tap(find.text('Reservado / Citado'));
      await tester.pumpAndSettle();
      expect(find.text('María González'), findsAtLeastNWidgets(1));

      await tester.tap(find.text('Atendido'));
      await tester.pumpAndSettle();
      expect(find.text('María González'), findsNothing);

      await tester.tap(find.text('Todos'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abrir ficha'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Presión sistólica (mmHg)'),
        '120',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Presión diastólica (mmHg)'),
        '80',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Peso (kg)'),
        '70',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Temperatura (°C)'),
        '36.5',
      );
      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, 'S · Subjetivo'),
        'Control general estable',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'O · Objetivo'),
        'Examen físico normal',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'A · Apreciación / Evaluación'),
        'Buena evolución',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'P · Plan'),
        'Mantener pautas',
      );

      await tester.scrollUntilVisible(
        find.text('Registrar encuentro'),
        300,
        scrollable: find
            .descendant(
              of: find.byType(ClinicalEncounterScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(find.text('Registrar encuentro'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Atendido').first);
      await tester.pumpAndSettle();
      expect(find.text('María González'), findsOneWidget);
      expect(homeViewModel.attendedCount, 1);
    },
  );

  testWidgets(
    'permite alternar entre grilla horaria y calendario semanal, filtrar y cancelar turno',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 960));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      final problemRepository = MockMedicalProblemRepository();

      final mondayAppointment = Appointment(
        id: 'turno_cal_1',
        doctor: TestFixtures.doctor1,
        patientId: TestFixtures.patient.id,
        reason: 'Control anual',
        dateTime: '09/11/2026 - 09:00 hs',
        office: 'Consultorio 304',
        branch: 'Sede Central',
        status: AppointmentStatus.booked,
      );
      final cancelledCopy = Appointment(
        id: mondayAppointment.id,
        doctor: mondayAppointment.doctor,
        patientId: mondayAppointment.patientId,
        reason: mondayAppointment.reason,
        dateTime: mondayAppointment.dateTime,
        office: mondayAppointment.office,
        branch: mondayAppointment.branch,
        status: AppointmentStatus.cancelled,
        isUpcoming: false,
      );

      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [mondayAppointment]);
      when(
        () => appointmentRepository.cancelAppointment(
          'turno_cal_1',
          cancellationReason: any(named: 'cancellationReason'),
        ),
      ).thenAnswer((_) async => cancelledCopy);
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);

      final homeViewModel = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
        clock: Clock.fixed(DateTime(2026, 11, 10, 10, 0)),
      );
      final encounterViewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: _FakeEncounterService(),
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: homeViewModel,
            encounterViewModel: encounterViewModel,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Today (10/11) has 0 appointments, CTA switches to all dates
      await tester.tap(find.byKey(const Key('view_all_appointments_button')));
      await tester.pumpAndSettle();

      // Switch to weekly calendar
      await tester.tap(find.text('Calendario semanal'));
      await tester.pumpAndSettle();
      expect(find.text('Semana 09/11 - 15/11'), findsOneWidget);
      expect(find.text('Lun 09/11'), findsOneWidget);
      expect(find.text('María González'), findsOneWidget);

      // Filter by patient query with no match and then clear
      await tester.enterText(find.byType(TextField).first, 'Inexistente');
      await tester.pumpAndSettle();
      expect(find.text('María González'), findsNothing);

      await tester.tap(find.text('Limpiar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('María González'), findsAtLeastNWidgets(1));

      // Cancel appointment via confirmation dialog with optional reason
      await tester.tap(find.byTooltip('Cancelar turno').first);
      await tester.pumpAndSettle();
      expect(find.text('Confirmar cancelación'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('cancellation_reason_field')),
        'Urgencia en guardia',
      );

      await tester.tap(find.text('Confirmar cancelación'));
      await tester.pumpAndSettle();

      verify(
        () => appointmentRepository.cancelAppointment(
          'turno_cal_1',
          cancellationReason: 'Urgencia en guardia',
        ),
      ).called(1);
      expect(
        homeViewModel.statusFor(homeViewModel.appointments.single),
        equals(HealthAppointmentStatus.cancelled),
      );
    },
  );

  testWidgets(
    'ClinicalEncounterScreen en Split View permite agregar diagnóstico antes de registrar el encuentro',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final problemRepository = MockMedicalProblemRepository();
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);
      when(
        () => problemRepository.createProblem(
          patientId: 'pac_123',
          title: 'Bronquitis aguda',
          category: MedicalProblemCategory.acute,
          encounterId: 'enc_test_1',
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems.first);

      final viewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: _FakeEncounterService(),
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ClinicalEncounterScreen(
            viewModel: viewModel,
            appointment: TestFixtures.upcomingAppointment,
            patient: TestFixtures.patient,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Split view keeps context visible while form scrolls
      expect(find.byType(VerticalDivider), findsOneWidget);
      expect(find.text('Femenino'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Presión sistólica (mmHg)'),
        '120',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Presión diastólica (mmHg)'),
        '80',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Peso (kg)'),
        '70',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Temperatura (°C)'),
        '36.8',
      );

      await tester.drag(find.byType(ListView).last, const Offset(0, -450));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'S · Subjetivo'),
        'Tos productiva',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'O · Objetivo'),
        'Roncus aislados',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'A · Apreciación / Evaluación'),
        'Bronquitis aguda',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'P · Plan'),
        'Hidratación y control',
      );

      await tester.drag(find.byType(ListView).last, const Offset(0, -350));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('medical_problem_title_field')),
        'Bronquitis aguda',
      );
      await tester.tap(find.byKey(const Key('add_medical_problem_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('pending_problem_chip_0')), findsOneWidget);
      expect(find.text('1 diagnóstico listo para vincular.'), findsOneWidget);

      await tester.tap(find.text('Registrar encuentro'));
      await tester.pumpAndSettle();

      verify(
        () => problemRepository.createProblem(
          patientId: 'pac_123',
          title: 'Bronquitis aguda',
          category: MedicalProblemCategory.acute,
          encounterId: 'enc_test_1',
        ),
      ).called(1);
    },
  );

  testWidgets(
    'turnos atendidos del día muestran Ver resumen con vitales y SOAP en vez de ficha en blanco',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      final problemRepository = MockMedicalProblemRepository();

      final attendedToday = Appointment(
        id: 'turno_att_1',
        doctor: TestFixtures.doctor1,
        patientId: TestFixtures.patient.id,
        reason: 'Control cardiológico',
        dateTime: '10/11/2026 - 09:00 hs',
        office: 'Consultorio 101',
        branch: 'Sede Central',
        status: AppointmentStatus.attended,
      );

      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [attendedToday]);
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);

      final fakeEncounterService = _FakeEncounterService(
        initialEncounters: [
          {
            'id': 'enc_att_1',
            'appointmentId': 'turno_att_1',
            'patientId': TestFixtures.patient.id,
            'doctorId': 'doc_1',
            'doctorName': 'Dr. Roberto Gómez',
            'specialty': 'Cardiología',
            'reason': 'Control cardiológico',
            'date': '2026-11-10T09:15:00.000Z',
            'vitals': {
              'systolicBP': 118,
              'diastolicBP': 76,
              'weight': 64.5,
              'temperature': 36.4,
            },
            'soap': {
              'subjective': 'Sin síntomas',
              'objective': 'PA 118/76 mmHg',
              'assessment': 'Normotensa',
              'plan': 'Control en 6 meses',
            },
          },
        ],
      );

      final homeViewModel = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
        clock: Clock.fixed(DateTime(2026, 11, 10, 10, 0)),
      );
      final encounterViewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: fakeEncounterService,
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: homeViewModel,
            encounterViewModel: encounterViewModel,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Ver resumen'), findsOneWidget);
      expect(find.text('Abrir ficha'), findsNothing);

      await tester.tap(find.text('Ver resumen'));
      await tester.pumpAndSettle();

      expect(find.text('Resumen de atención · María González'), findsOneWidget);
      expect(find.text('Normotensa'), findsOneWidget);
      expect(find.text('Control en 6 meses'), findsOneWidget);
      expect(find.text('Nueva evolución'), findsOneWidget);
    },
  );

  testWidgets(
    'Pacientes permite iniciar consulta espontánea en Todo el padrón y Encuentros consulta GET /encounters',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1200, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const walkInPatient = Patient(
        id: 'pac_walkin',
        name: 'Carlos Santoro',
        dni: '12345678',
        birthDate: '20/04/1985',
        sex: 'Masculino',
        phone: '2614445566',
        email: 'carlos@vitalis.com',
        address: 'Av. San Martín 1234',
        plan: 'OSDE',
        photoUrl: '',
        metrics: [],
      );

      final appointmentRepository = MockAppointmentRepository();
      final patientRepository = MockPatientRepository();
      final problemRepository = MockMedicalProblemRepository();

      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient, walkInPatient]);
      when(() => patientRepository.searchPatients(any()))
          .thenAnswer((_) async => [walkInPatient]);
      when(
        () => problemRepository.getProblems(
          patientId: any(named: 'patientId'),
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => const []);

      final fakeEncounterService = _FakeEncounterService(
        initialEncounters: [
          {
            '_id': 'enc_real_1',
            'patientId': {
              '_id': 'pac_walkin',
              'firstName': 'Carlos',
              'lastName': 'Santoro',
              'dni': '12345678',
            },
            'practitionerId': {
              '_id': 'doc_1',
              'firstName': 'Roberto',
              'lastName': 'Gómez',
            },
            'reasonForVisit': 'Dolor torácico leve',
            'date': '2026-11-10T11:00:00.000Z',
            'vitals': {
              'systolicBP': 130,
              'diastolicBP': 85,
              'weight': 78,
              'temperature': 36.6,
            },
            'soap': {
              'subjective': 'Opresión leve',
              'objective': 'ECG sin cambios agudos',
              'assessment': 'Dolor torácico atípico',
              'plan': 'Control y laboratorio',
            },
          },
        ],
      );

      final homeViewModel = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
      );
      final encounterViewModel = ClinicalEncounterViewModel(
        encounterRepository: ClinicalEncounterRepository(
          service: fakeEncounterService,
        ),
        medicalProblemRepository: problemRepository,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: HealthStaffHomeScreen(
            viewModel: homeViewModel,
            encounterViewModel: encounterViewModel,
            doctorId: 'doc_1',
            doctorName: 'Dr. Roberto Gómez',
            specialty: 'Cardiología',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Switch to Encounters tab and verify real GET /encounters data loads
      await tester.tap(find.text('Encuentros'));
      await tester.pumpAndSettle();

      expect(find.text('Encuentros por paciente'), findsOneWidget);
      expect(find.text('Carlos Santoro'), findsOneWidget);
      expect(find.text('1 encuentros · 1 pacientes'), findsOneWidget);

      // Expand Carlos Santoro card to verify SOAP details and Nueva evolución
      await tester.tap(find.text('Carlos Santoro'));
      await tester.pumpAndSettle();
      expect(find.text('Dolor torácico leve'), findsOneWidget);
      expect(find.text('Nueva evolución'), findsOneWidget);

      // Switch to Patients tab -> "Con turno" only shows María González
      await tester.tap(find.text('Pacientes'));
      await tester.pumpAndSettle();
      expect(find.text('María González'), findsOneWidget);
      expect(find.text('Carlos Santoro'), findsNothing);

      // Toggle to "Todo el padrón" -> Carlos Santoro appears with Consulta espontánea
      await tester.tap(find.text('Todo el padrón'));
      await tester.pumpAndSettle();
      expect(find.text('Carlos Santoro'), findsOneWidget);
      expect(find.text('Consulta espontánea'), findsOneWidget);

      // Open walk-in encounter for Carlos Santoro
      await tester.tap(find.byTooltip('Abrir ficha de Carlos Santoro'));
      await tester.pumpAndSettle();
      expect(find.text('Atención · Carlos Santoro'), findsOneWidget);
    },
  );
}
