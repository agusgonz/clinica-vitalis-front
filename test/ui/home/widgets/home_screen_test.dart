import 'package:clinica_vitalis_app/ui/appointments/view_models/appointment_view_model.dart';
import 'package:clinica_vitalis_app/ui/home/view_models/home_view_model.dart';
import 'package:clinica_vitalis_app/ui/home/widgets/home_screen.dart';
import 'package:clinica_vitalis_app/ui/medical_history/view_models/medical_history_view_model.dart';
import 'package:clinica_vitalis_app/ui/my_appointments/view_models/my_appointments_view_model.dart';
import 'package:clinica_vitalis_app/ui/settings/view_models/settings_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('HomeScreen', () {
    late MockPatientRepository mockPatientRepo;
    late MockNotificationRepository mockNotificationRepo;
    late MockAppointmentRepository mockAppointmentRepo;
    late MockMedicalHistoryRepository mockMedicalHistoryRepo;
    late MockMedicalProblemRepository mockMedicalProblemRepo;

    late HomeViewModel homeViewModel;
    late AppointmentViewModel appointmentViewModel;
    late MyAppointmentsViewModel myAppointmentsViewModel;
    late MedicalHistoryViewModel medicalHistoryViewModel;
    late SettingsViewModel settingsViewModel;

    setUp(() {
      mockPatientRepo = MockPatientRepository();
      mockNotificationRepo = MockNotificationRepository();
      mockAppointmentRepo = MockAppointmentRepository();
      mockMedicalHistoryRepo = MockMedicalHistoryRepository();
      mockMedicalProblemRepo = MockMedicalProblemRepository();

      when(
        () => mockPatientRepo.getProfile(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.patient);
      when(
        () => mockNotificationRepo.getNotifications(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.notifications);
      when(
        () => mockAppointmentRepo.getAvailableDoctors(),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(
        () => mockAppointmentRepo.getScheduledAppointments(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer(
        (_) async => [
          TestFixtures.upcomingAppointment,
          TestFixtures.finishedAppointment,
        ],
      );
      when(
        () => mockMedicalHistoryRepo.getRecords(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.documents);
      when(
        () => mockMedicalHistoryRepo.getMedicalHistory(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalHistory);
      when(
        () => mockMedicalHistoryRepo.getLatestEncounter(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.encounter);
      when(
        () => mockMedicalProblemRepo.getProblems(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);

      homeViewModel = HomeViewModel(
        patientRepository: mockPatientRepo,
        notificationRepository: mockNotificationRepo,
        appointmentRepository: mockAppointmentRepo,
        medicalHistoryRepository: mockMedicalHistoryRepo,
        medicalProblemRepository: mockMedicalProblemRepo,
      );
      appointmentViewModel = AppointmentViewModel(
        repository: mockAppointmentRepo,
        notificationRepository: mockNotificationRepo,
      );
      myAppointmentsViewModel = MyAppointmentsViewModel(
        repository: mockAppointmentRepo,
        notificationRepository: mockNotificationRepo,
      );
      medicalHistoryViewModel = MedicalHistoryViewModel(
        repository: mockMedicalHistoryRepo,
      );
      settingsViewModel = SettingsViewModel(patientRepository: mockPatientRepo);
    });

    Widget createHomeScreen() {
      return MaterialApp(
        home: HomeScreen(
          viewModel: homeViewModel,
          appointmentViewModel: appointmentViewModel,
          myAppointmentsViewModel: myAppointmentsViewModel,
          medicalHistoryViewModel: medicalHistoryViewModel,
          settingsViewModel: settingsViewModel,
        ),
      );
    }

    testWidgets(
      'muestra CircularProgressIndicator mientras status es loading y patient es null',
      (tester) async {
        await tester.pumpWidget(createHomeScreen());

        expect(find.byType(CircularProgressIndicator), findsOneWidget);
      },
    );

    testWidgets(
      'muestra botón Reintentar cuando la carga inicial falla y permite recargar',
      (tester) async {
        when(() => mockPatientRepo.getProfile())
            .thenThrow(Exception('Error inicial'));
        await homeViewModel.load();

        await tester.pumpWidget(createHomeScreen());
        expect(find.text('Reintentar'), findsOneWidget);

        // Reconfigure the mock so retrying succeeds
        when(() => mockPatientRepo.getProfile())
            .thenAnswer((_) async => TestFixtures.patient);
        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('¡Hola, María!'), findsOneWidget);
      },
    );

    testWidgets(
      'renderiza dashboard completo, muestra/oculta notificaciones y abre modales',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await homeViewModel.load();
        await appointmentViewModel.load();
        await myAppointmentsViewModel.load();
        await medicalHistoryViewModel.load();
        await settingsViewModel.load();

        await tester.pumpWidget(createHomeScreen());
        await tester.pump();

        // Dashboard sections
        expect(find.text('¡Hola, María!'), findsOneWidget);
        expect(find.text('Próximo Turno Confirmado'), findsOneWidget);
        expect(find.text('¿QUÉ DESEAS REALIZAR?'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('PROBLEMAS MÉDICOS Y ANTECEDENTES'),
          250,
          scrollable: find.byType(Scrollable).last,
        );
        expect(find.text('ÚLTIMA CONSULTA Y FORMULARIOS'), findsOneWidget);
        expect(find.text('PROBLEMAS MÉDICOS Y ANTECEDENTES'), findsOneWidget);

        // Floating notifications panel is initially hidden
        expect(find.text('NOTIFICACIONES'), findsNothing);

        // Open notifications by tapping the bell icon in ClinicHeader
        await tester.tap(find.byIcon(Icons.notifications_none_rounded));
        await tester.pump();

        expect(find.text('NOTIFICACIONES'), findsOneWidget);
        expect(find.text('Turno Recordatorio'), findsOneWidget);
        expect(find.text('Resultado Disponible'), findsOneWidget);
        expect(find.text('Aviso General'), findsOneWidget);

        // Close notifications using its X icon
        await tester.ensureVisible(find.byIcon(Icons.close));
        await tester.tap(find.byIcon(Icons.close));
        await tester.pump();
        expect(find.text('NOTIFICACIONES'), findsNothing);

        // Tapping Home in the bottom bar shows a toast
        await tester.tap(find.text('Inicio'));
        await tester.pump();
        expect(find.text('Inicio / Dashboard'), findsOneWidget);

        // Open My Appointments modal from the bottom bar
        await tester.tap(find.text('Mis Turnos'));
        await tester.pumpAndSettle();
        expect(find.text('Mis Turnos Agendados'), findsOneWidget);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();
        expect(find.text('Mis Turnos Agendados'), findsNothing);
      },
    );

    testWidgets(
      'refresca los datos al reanudar la app y libera el listener al desmontar',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        when(() => mockPatientRepo.getProfile(forceRefresh: true))
            .thenAnswer((_) async => TestFixtures.patient);
        when(() => mockNotificationRepo.getNotifications(forceRefresh: true))
            .thenAnswer((_) async => TestFixtures.notifications);
        when(
          () =>
              mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
        ).thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
        when(
          () => mockMedicalHistoryRepo.getLatestEncounter(forceRefresh: true),
        ).thenAnswer((_) async => TestFixtures.encounter);
        when(() => mockMedicalProblemRepo.getProblems(forceRefresh: true))
            .thenAnswer((_) async => TestFixtures.medicalProblems);

        await homeViewModel.load();
        await tester.pumpWidget(createHomeScreen());
        await tester.pump();
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();

        verify(() => mockPatientRepo.getProfile(forceRefresh: true)).called(1);
        verify(
          () =>
              mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
        ).called(1);

        await tester.pumpWidget(const SizedBox.shrink());
      },
    );

    testWidgets(
      'botón Cancelar Turno muestra diálogo de confirmación y cancela la cita',
      (tester) async {
        when(
          () => mockAppointmentRepo.cancelAppointment(
            TestFixtures.upcomingAppointment.id,
          ),
        ).thenAnswer((_) async => TestFixtures.finishedAppointment);

        await homeViewModel.load();

        await tester.pumpWidget(createHomeScreen());
        await tester.pump();

        expect(find.text('Cancelar Turno'), findsOneWidget);

        await tester.tap(find.text('Cancelar Turno'));
        await tester.pumpAndSettle();

        expect(find.text('¿Cancelar este turno?'), findsOneWidget);

        await tester.tap(find.text('Confirmar Cancelación'));
        await tester.pumpAndSettle();

        verify(
          () => mockAppointmentRepo.cancelAppointment(
            TestFixtures.upcomingAppointment.id,
          ),
        ).called(1);
      },
    );

    testWidgets(
      'al abrir Pedir Turno con AppointmentViewModel compartido sin cargar, ejecuta load() bajo demanda',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        when(() => mockAppointmentRepo.getSpecialties())
            .thenAnswer((_) async => ['Cardiología', 'Dermatología']);
        when(
          () => mockAppointmentRepo.getAvailableSlots(
            doctorId: any(named: 'doctorId'),
            date: any(named: 'date'),
          ),
        ).thenAnswer((_) async => []);
        when(() => mockAppointmentRepo.loadBookingDraft())
            .thenAnswer((_) async => null);

        await homeViewModel.load();

        await tester.pumpWidget(createHomeScreen());
        await tester.pump();

        verifyNever(() => mockAppointmentRepo.getAvailableDoctors());

        await tester.tap(find.text('Pedir Turno').first);
        await tester.pumpAndSettle();

        verify(() => mockAppointmentRepo.getAvailableDoctors()).called(1);
        expect(appointmentViewModel.doctors, hasLength(2));
        expect(find.text(TestFixtures.doctor2.name), findsAtLeastNWidgets(1));
      },
    );

    testWidgets(
      'muestra barra inferior en ancho < 600 y NavigationRail en ancho >= 600',
      (tester) async {
        await homeViewModel.load();

        tester.view.devicePixelRatio = 1.0;
        tester.view.physicalSize = const Size(560, 900);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(createHomeScreen());
        await tester.pump();
        expect(find.byType(NavigationBar), findsOneWidget);
        expect(find.byType(NavigationRail), findsNothing);
        expect(find.text('Historial'), findsOneWidget);

        tester.view.physicalSize = const Size(700, 900);
        await tester.pump();
        expect(find.byType(NavigationBar), findsNothing);
        expect(find.byType(NavigationRail), findsOneWidget);
        expect(find.text('Historial'), findsNothing);
      },
    );

    testWidgets(
      'E12: pasa el conteo real de turnos activos a QuickActionsGrid y oculta la tarjeta al cancelar el último turno',
      (tester) async {
        await homeViewModel.load();
        await tester.pumpWidget(createHomeScreen());
        await tester.pump();

        expect(find.text('1 Activo'), findsOneWidget);
        expect(find.text('Próximo Turno Confirmado'), findsOneWidget);

        when(() => mockAppointmentRepo.getScheduledAppointments())
            .thenAnswer((_) async => [TestFixtures.finishedAppointment]);
        await homeViewModel.load();
        await tester.pump();

        expect(find.text('1 Activo'), findsNothing);
        expect(find.text('Próximo Turno Confirmado'), findsNothing);
      },
    );

    testWidgets(
      'C01: carga bajo demanda MyAppointmentsViewModel al abrir Mis Turnos con forceRefresh y recarga Home al cerrar',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await homeViewModel.load();
        clearInteractions(mockAppointmentRepo);
        await tester.pumpWidget(createHomeScreen());
        await tester.pump();

        verifyNever(
          () => mockAppointmentRepo.getScheduledAppointments(
            forceRefresh: any(named: 'forceRefresh'),
          ),
        );

        await tester.tap(find.text('Mis Turnos'));
        await tester.pumpAndSettle();

        expect(find.text('Mis Turnos Agendados'), findsOneWidget);
        verify(
          () =>
              mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
        ).called(1);

        await tester.tap(find.byIcon(Icons.close));
        await tester.pumpAndSettle();

        verify(
          () =>
              mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
        ).called(1);
      },
    );

    testWidgets(
      'supports pull-to-refresh on dashboard to force refresh patient data',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await homeViewModel.load();
        clearInteractions(mockPatientRepo);
        clearInteractions(mockAppointmentRepo);

        await tester.pumpWidget(createHomeScreen());
        await tester.pump();

        expect(find.byType(RefreshIndicator), findsOneWidget);

        await tester.fling(
          find.text('Próximo Turno Confirmado'),
          const Offset(0, 400),
          1000,
        );
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.pumpAndSettle();

        verify(() => mockPatientRepo.getProfile(forceRefresh: true)).called(1);
        verify(
          () =>
              mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
        ).called(1);
      },
    );

    testWidgets(
      'tocar Ver Todo en Problemas Médicos abre Mi Historia Clínica en la pestaña Diagnósticos',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1400));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await homeViewModel.load();
        await tester.pumpWidget(createHomeScreen());
        await tester.pump();

        await tester.scrollUntilVisible(
          find.text('Ver Todo'),
          250,
          scrollable: find.byType(Scrollable).last,
        );
        await tester.tap(find.text('Ver Todo'));
        await tester.pumpAndSettle();

        expect(find.text('Mi Historia Clínica'), findsOneWidget);
        expect(find.byType(ChoiceChip), findsNWidgets(4));
        expect(
          find.text('Hipertensión Arterial Primaria'),
          findsAtLeastNWidgets(1),
        );
        expect(
          find.text('Fractura de Clavícula Izquierda'),
          findsAtLeastNWidgets(1),
        );
      },
    );
  });
}
