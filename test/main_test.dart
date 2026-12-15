import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/domain/models/auth_user.dart';
import 'package:clinica_vitalis_app/main.dart';
import 'package:clinica_vitalis_app/ui/admin/view_models/admin_home_view_model.dart';
import 'package:clinica_vitalis_app/ui/admin/widgets/admin_home_screen.dart';
import 'package:clinica_vitalis_app/ui/appointments/view_models/appointment_view_model.dart';
import 'package:clinica_vitalis_app/ui/auth/view_models/auth_view_model.dart';
import 'package:clinica_vitalis_app/ui/auth/widgets/login_screen.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_directory_view_model.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_schedule_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/clinical_encounter_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/health_staff_home_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/widgets/health_staff_home_screen.dart';
import 'package:clinica_vitalis_app/ui/home/view_models/home_view_model.dart';
import 'package:clinica_vitalis_app/ui/home/widgets/home_screen.dart';
import 'package:clinica_vitalis_app/ui/medical_history/view_models/medical_history_view_model.dart';
import 'package:clinica_vitalis_app/ui/my_appointments/view_models/my_appointments_view_model.dart';
import 'package:clinica_vitalis_app/ui/patients/view_models/patient_registry_view_model.dart';
import 'package:clinica_vitalis_app/ui/settings/view_models/settings_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import 'helpers/mocks.dart';

void main() {
  group('ClinicaVitalisApp', () {
    late MockAuthRepository mockAuthRepo;
    late MockPatientRepository mockPatientRepo;
    late MockNotificationRepository mockNotificationRepo;
    late MockAppointmentRepository mockAppointmentRepo;
    late MockMedicalHistoryRepository mockMedicalHistoryRepo;

    late MockMedicalProblemRepository mockMedicalProblemRepo;
    late AuthViewModel authVM;
    late HomeViewModel homeVM;
    late AppointmentViewModel appointmentVM;
    late MyAppointmentsViewModel myAppointmentsVM;
    late MedicalHistoryViewModel medicalHistoryVM;
    late SettingsViewModel settingsVM;

    setUp(() async {
      mockAuthRepo = MockAuthRepository();
      mockPatientRepo = MockPatientRepository();
      mockNotificationRepo = MockNotificationRepository();
      mockAppointmentRepo = MockAppointmentRepository();
      mockMedicalHistoryRepo = MockMedicalHistoryRepository();
      mockMedicalProblemRepo = MockMedicalProblemRepository();

      when(() => mockAuthRepo.isAuthenticated).thenReturn(false);
      when(() => mockAuthRepo.currentUser).thenReturn(null);
      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => TestFixtures.notifications);
      when(() => mockAppointmentRepo.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => mockMedicalHistoryRepo.getRecords())
          .thenAnswer((_) async => TestFixtures.documents);
      when(() => mockMedicalHistoryRepo.getMedicalHistory())
          .thenAnswer((_) async => TestFixtures.medicalHistory);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => TestFixtures.encounter);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => TestFixtures.medicalProblems);

      authVM = AuthViewModel(authRepository: mockAuthRepo);
      homeVM = HomeViewModel(
        patientRepository: mockPatientRepo,
        notificationRepository: mockNotificationRepo,
        appointmentRepository: mockAppointmentRepo,
        medicalHistoryRepository: mockMedicalHistoryRepo,
        medicalProblemRepository: mockMedicalProblemRepo,
      );
      appointmentVM = AppointmentViewModel(
        repository: mockAppointmentRepo,
        notificationRepository: mockNotificationRepo,
      );
      myAppointmentsVM = MyAppointmentsViewModel(
        repository: mockAppointmentRepo,
        notificationRepository: mockNotificationRepo,
      );
      medicalHistoryVM = MedicalHistoryViewModel(
        repository: mockMedicalHistoryRepo,
      );
      settingsVM = SettingsViewModel(patientRepository: mockPatientRepo);

      await homeVM.load();
      await appointmentVM.load();
      await myAppointmentsVM.load();
      await medicalHistoryVM.load();
      await settingsVM.load();
    });

    Widget createWidgetUnderTest() {
      return ClinicaVitalisApp(
        authViewModel: authVM,
        homeViewModel: homeVM,
        appointmentViewModel: appointmentVM,
        myAppointmentsViewModel: myAppointmentsVM,
        medicalHistoryViewModel: medicalHistoryVM,
        settingsViewModel: settingsVM,
      );
    }

    testWidgets(
      'al abrir la app sin sesión iniciada muestra directamente LoginScreen y bloquea acceso a HomeScreen',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(createWidgetUnderTest());

        final materialApp = tester.widget<MaterialApp>(
          find.byType(MaterialApp),
        );
        expect(materialApp.title, equals('Clínica Vitalis'));
        expect(materialApp.debugShowCheckedModeBanner, isFalse);
        expect(materialApp.theme?.useMaterial3, isTrue);

        // Must display LoginScreen
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.text('Iniciar Sesión'), findsOneWidget);

        // HomeScreen must NOT be visible
        expect(find.byType(HomeScreen), findsNothing);
        expect(find.text('¡Hola, María!'), findsNothing);
      },
    );

    testWidgets(
      'una vez autenticado, desbloquea y muestra HomeScreen con los datos del paciente',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        when(
          () => mockAuthRepo.login(
            email: 'maria.gonzalez@email.com',
            password: '1234',
          ),
        ).thenAnswer((_) async => TestFixtures.authUser);

        await tester.pumpWidget(createWidgetUnderTest());
        expect(find.byType(LoginScreen), findsOneWidget);

        // Sign in with Maria's credentials
        when(() => mockAuthRepo.isAuthenticated).thenReturn(true);
        when(() => mockAuthRepo.currentUser).thenReturn(TestFixtures.authUser);
        await authVM.login(email: 'maria.gonzalez@email.com', password: '1234');
        await tester.pumpAndSettle();

        // HomeScreen is now visible and LoginScreen is gone
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('¡Hola, María!'), findsOneWidget);
        expect(find.byType(LoginScreen), findsNothing);
      },
    );

    testWidgets('dirige Personal de Salud a su agenda clínica', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1200));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const staffUser = AuthUser(
        id: 'doc_1',
        dni: '25111222',
        name: 'Dr. Roberto Gómez',
        email: 'roberto.gomez@vitalis.com',
        role: UserRole.healthStaff,
        specialty: 'Cardiología',
      );
      when(() => mockAuthRepo.isAuthenticated).thenReturn(true);
      when(() => mockAuthRepo.currentUser).thenReturn(staffUser);
      when(() => mockPatientRepo.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);

      await tester.pumpWidget(
        ClinicaVitalisApp(
          authViewModel: authVM,
          appointmentRepository: mockAppointmentRepo,
          patientRepository: mockPatientRepo,
          medicalHistoryRepository: mockMedicalHistoryRepo,
          medicalProblemRepository: mockMedicalProblemRepo,
          healthStaffHomeViewModel: HealthStaffHomeViewModel(
            appointmentRepository: mockAppointmentRepo,
            patientRepository: mockPatientRepo,
          ),
          clinicalEncounterViewModel: ClinicalEncounterViewModel(
            encounterRepository: ClinicalEncounterRepository(
              service: InMemoryClinicalEncounterService(),
            ),
            medicalProblemRepository: mockMedicalProblemRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(HealthStaffHomeScreen), findsOneWidget);
      expect(find.text('Agenda de atención'), findsOneWidget);
      expect(find.text('Hola, Dr. Roberto Gómez'), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('dirige el rol administrativo al panel operativo', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      const adminUser = AuthUser(
        id: 'adm_001',
        dni: '30999888',
        name: 'Carlos López',
        email: 'carlos.lopez@vitalis.com',
        role: UserRole.administrative,
      );
      when(() => mockAuthRepo.isAuthenticated).thenReturn(true);
      when(() => mockAuthRepo.currentUser).thenReturn(adminUser);
      when(() => mockPatientRepo.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);

      await tester.pumpWidget(
        ClinicaVitalisApp(
          authViewModel: AuthViewModel(authRepository: mockAuthRepo),
          adminHomeViewModel: AdminHomeViewModel(
            patientRepository: mockPatientRepo,
            appointmentRepository: mockAppointmentRepo,
          ),
          patientRegistryViewModel: PatientRegistryViewModel(
            patientRepository: mockPatientRepo,
          ),
          doctorDirectoryViewModel: DoctorDirectoryViewModel(
            repository: mockAppointmentRepo,
          ),
          doctorScheduleViewModel: DoctorScheduleViewModel(
            repository: mockAppointmentRepo,
          ),
          appointmentViewModel: AppointmentViewModel(
            repository: mockAppointmentRepo,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(AdminHomeScreen), findsOneWidget);
      expect(find.text('Panel operativo'), findsOneWidget);
      expect(find.byTooltip('Cuenta de Carlos López'), findsOneWidget);
      expect(find.byType(HomeScreen), findsNothing);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets(
      'actúa como Composition Root pasando repositorios y crea HomeViewModel on-demand',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final mockPatientRepo = MockPatientRepository();
        final mockNotificationRepo = MockNotificationRepository();
        final mockAppointmentRepo = MockAppointmentRepository();
        final mockMedicalHistoryRepo = MockMedicalHistoryRepository();
        final mockMedicalProblemRepo = MockMedicalProblemRepository();

        when(() => mockPatientRepo.getProfile())
            .thenAnswer((_) async => TestFixtures.patient);
        when(() => mockNotificationRepo.getNotifications())
            .thenAnswer((_) async => TestFixtures.notifications);
        when(() => mockAppointmentRepo.getAvailableDoctors())
            .thenAnswer((_) async => [TestFixtures.doctor1]);
        when(() => mockAppointmentRepo.getScheduledAppointments())
            .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
        when(() => mockMedicalHistoryRepo.getRecords())
            .thenAnswer((_) async => TestFixtures.documents);
        when(() => mockMedicalHistoryRepo.getMedicalHistory())
            .thenAnswer((_) async => TestFixtures.medicalHistory);
        when(() => mockMedicalHistoryRepo.getLatestEncounter())
            .thenAnswer((_) async => TestFixtures.encounter);
        when(() => mockMedicalProblemRepo.getProblems())
            .thenAnswer((_) async => TestFixtures.medicalProblems);

        when(() => mockAuthRepo.isAuthenticated).thenReturn(true);
        when(() => mockAuthRepo.currentUser).thenReturn(TestFixtures.authUser);

        await tester.pumpWidget(
          ClinicaVitalisApp(
            authViewModel: AuthViewModel(authRepository: mockAuthRepo),
            patientRepository: mockPatientRepo,
            notificationRepository: mockNotificationRepo,
            appointmentRepository: mockAppointmentRepo,
            medicalHistoryRepository: mockMedicalHistoryRepo,
            medicalProblemRepository: mockMedicalProblemRepo,
          ),
        );

        // Renders while loading and then displays data
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.text('¡Hola, María!'), findsOneWidget);
        expect(find.text('Próximo Turno Confirmado'), findsOneWidget);
      },
    );

    testWidgets(
      'logging out from SettingsModal invokes logout and returns to LoginScreen',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        var authenticated = true;
        when(() => mockAuthRepo.isAuthenticated)
            .thenAnswer((_) => authenticated);
        when(() => mockAuthRepo.currentUser)
            .thenAnswer((_) => authenticated ? TestFixtures.authUser : null);
        when(() => mockAuthRepo.logout()).thenAnswer((_) async {
          authenticated = false;
        });

        await tester.pumpWidget(createWidgetUnderTest());
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);

        await tester.tap(find.text('Ajustes'));
        await tester.pumpAndSettle();

        expect(find.text('Cerrar Sesión'), findsOneWidget);

        await tester.tap(find.text('Cerrar Sesión'));
        await tester.pumpAndSettle();

        verify(() => mockAuthRepo.logout()).called(1);
        expect(find.byType(LoginScreen), findsOneWidget);
        expect(find.byType(HomeScreen), findsNothing);
      },
    );

    testWidgets(
      'al iniciar en LoginScreen sin sesión no consulta practitioners ni especialidades',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final freshAppointmentRepo = MockAppointmentRepository();
        when(() => mockAuthRepo.isAuthenticated).thenReturn(false);
        when(() => mockAuthRepo.currentUser).thenReturn(null);

        await tester.pumpWidget(
          ClinicaVitalisApp(
            authViewModel: AuthViewModel(authRepository: mockAuthRepo),
            appointmentRepository: freshAppointmentRepo,
            appointmentViewModel: AppointmentViewModel(
              repository: freshAppointmentRepo,
              notificationRepository: mockNotificationRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(LoginScreen), findsOneWidget);
        verifyNever(() => freshAppointmentRepo.getAvailableDoctors());
        verifyNever(() => freshAppointmentRepo.getSpecialties());
      },
    );

    testWidgets(
      'muestra portal administrativo no configurado si falta appointmentViewModel',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1100, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        const adminUser = AuthUser(
          id: 'adm_002',
          dni: '30999889',
          name: 'Carlos López',
          email: 'carlos.lopez@vitalis.com',
          role: UserRole.administrative,
        );
        when(() => mockAuthRepo.isAuthenticated).thenReturn(true);
        when(() => mockAuthRepo.currentUser).thenReturn(adminUser);
        when(() => mockPatientRepo.getPatients(forceRefresh: false))
            .thenAnswer((_) async => [TestFixtures.patient]);

        await tester.pumpWidget(
          ClinicaVitalisApp(
            authViewModel: AuthViewModel(authRepository: mockAuthRepo),
            adminHomeViewModel: AdminHomeViewModel(
              patientRepository: mockPatientRepo,
              appointmentRepository: mockAppointmentRepo,
            ),
            patientRegistryViewModel: PatientRegistryViewModel(
              patientRepository: mockPatientRepo,
            ),
            doctorDirectoryViewModel: DoctorDirectoryViewModel(
              repository: mockAppointmentRepo,
            ),
            doctorScheduleViewModel: DoctorScheduleViewModel(
              repository: mockAppointmentRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('El portal administrativo no está configurado.'),
          findsOneWidget,
        );
        expect(find.byType(AdminHomeScreen), findsNothing);
      },
    );

    testWidgets(
      'handleNotificationPayload de historia clínica usa el MedicalHistoryRepository inyectado',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(800, 1200));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        when(() => mockAuthRepo.isAuthenticated).thenReturn(true);
        when(() => mockAuthRepo.currentUser).thenReturn(TestFixtures.authUser);

        await tester.pumpWidget(
          ClinicaVitalisApp(
            authViewModel: AuthViewModel(authRepository: mockAuthRepo),
            homeViewModel: homeVM,
            appointmentViewModel: appointmentVM,
            myAppointmentsViewModel: myAppointmentsVM,
            medicalHistoryViewModel: medicalHistoryVM,
            settingsViewModel: settingsVM,
            appointmentRepository: mockAppointmentRepo,
            notificationRepository: mockNotificationRepo,
            medicalHistoryRepository: mockMedicalHistoryRepo,
            initialPayload: 'history_123',
          ),
        );
        await tester.pumpAndSettle();

        verify(() => mockMedicalHistoryRepo.getMedicalHistory())
            .called(greaterThanOrEqualTo(1));
      },
    );
  });
}
