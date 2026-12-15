import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/ui/admin/view_models/admin_appointments_view_model.dart';
import 'package:clinica_vitalis_app/ui/admin/view_models/admin_home_view_model.dart';
import 'package:clinica_vitalis_app/ui/admin/widgets/admin_home_screen.dart';
import 'package:clinica_vitalis_app/ui/appointments/view_models/appointment_view_model.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/core/view_models/connectivity_view_model.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_directory_view_model.dart';
import 'package:clinica_vitalis_app/ui/doctors/view_models/doctor_schedule_view_model.dart';
import 'package:clinica_vitalis_app/ui/patients/view_models/patient_registry_view_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/fake_connectivity_service.dart';
import '../../../helpers/mocks.dart';

void main() {
  testWidgets('muestra el resumen y los accesos administrativos', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(1100, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final patientRepository = MockPatientRepository();
    final appointmentRepository = MockAppointmentRepository();
    when(() => patientRepository.getPatients(forceRefresh: false))
        .thenAnswer((_) async => [TestFixtures.patient]);
    when(() => appointmentRepository.getAvailableDoctors())
        .thenAnswer((_) async => [TestFixtures.doctor1]);
    when(() => appointmentRepository.getScheduledAppointments())
        .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

    final adminViewModel = AdminHomeViewModel(
      patientRepository: patientRepository,
      appointmentRepository: appointmentRepository,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AdminHomeScreen(
          viewModel: adminViewModel,
          patientRegistryViewModel: PatientRegistryViewModel(
            patientRepository: patientRepository,
          ),
          doctorDirectoryViewModel: DoctorDirectoryViewModel(
            repository: appointmentRepository,
          ),
          doctorScheduleViewModel: DoctorScheduleViewModel(
            repository: appointmentRepository,
          ),
          appointmentViewModel: AppointmentViewModel(
            repository: appointmentRepository,
            initialDate: DateTime(2026, 8, 21),
          ),
          userName: 'Carlos López',
          onLogout: () async {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Portal administrativo'), findsOneWidget);
    expect(find.text('Panel operativo'), findsOneWidget);
    expect(find.text('Pacientes registrados'), findsOneWidget);
    expect(find.text('Profesionales activos'), findsOneWidget);
    expect(find.text('Turnos confirmados'), findsOneWidget);
    expect(find.text('Padrón de pacientes'), findsOneWidget);
    expect(find.text('Directorio médico'), findsOneWidget);
    expect(find.text('Agendas y disponibilidad'), findsOneWidget);
    expect(find.text('Monitor de turnos'), findsOneWidget);
    expect(adminViewModel.status, LoadingStatus.success);
  });

  testWidgets(
    'desde Turnos permite seleccionar paciente y abrir calendario y horarios',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final patientRepository = MockPatientRepository();
      final appointmentRepository = MockAppointmentRepository();
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(() => appointmentRepository.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

      await tester.pumpWidget(
        MaterialApp(
          home: AdminHomeScreen(
            viewModel: AdminHomeViewModel(
              patientRepository: patientRepository,
              appointmentRepository: appointmentRepository,
            ),
            adminAppointmentsViewModel: AdminAppointmentsViewModel(
              appointmentRepository: appointmentRepository,
              patientRepository: patientRepository,
            ),
            patientRegistryViewModel: PatientRegistryViewModel(
              patientRepository: patientRepository,
            ),
            doctorDirectoryViewModel: DoctorDirectoryViewModel(
              repository: appointmentRepository,
            ),
            doctorScheduleViewModel: DoctorScheduleViewModel(
              repository: appointmentRepository,
            ),
            appointmentViewModel: AppointmentViewModel(
              repository: appointmentRepository,
            ),
            userName: 'Carlos López',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Turnos'));
      await tester.pumpAndSettle();
      expect(find.text('Agenda de turnos'), findsOneWidget);

      await tester.tap(find.text('Agendar turno'));
      await tester.pumpAndSettle();
      expect(find.text('Seleccionar paciente'), findsOneWidget);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('María González'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Solicitar Nuevo Turno'), findsOneWidget);

      await tester.tap(find.byTooltip('Elegir fecha'));
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsOneWidget);
    },
  );

  testWidgets('refresca el resumen al reanudar la aplicación', (tester) async {
    final patientRepository = MockPatientRepository();
    final appointmentRepository = MockAppointmentRepository();
    when(
      () => patientRepository.getPatients(
        forceRefresh: any(named: 'forceRefresh'),
      ),
    ).thenAnswer((_) async => [TestFixtures.patient]);
    when(() => appointmentRepository.getAvailableDoctors())
        .thenAnswer((_) async => [TestFixtures.doctor1]);
    when(() => appointmentRepository.getScheduledAppointments())
        .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

    await tester.pumpWidget(
      MaterialApp(
        home: AdminHomeScreen(
          viewModel: AdminHomeViewModel(
            patientRepository: patientRepository,
            appointmentRepository: appointmentRepository,
          ),
          patientRegistryViewModel: PatientRegistryViewModel(
            patientRepository: patientRepository,
          ),
          doctorDirectoryViewModel: DoctorDirectoryViewModel(
            repository: appointmentRepository,
          ),
          doctorScheduleViewModel: DoctorScheduleViewModel(
            repository: appointmentRepository,
          ),
          appointmentViewModel: AppointmentViewModel(
            repository: appointmentRepository,
          ),
          userName: 'Admin',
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
    'alterna entre NavigationBar (< 600 px) y NavigationRail (>= 600 px)',
    (tester) async {
      final patientRepository = MockPatientRepository();
      final appointmentRepository = MockAppointmentRepository();
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(() => appointmentRepository.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(480, 900);
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: AdminHomeScreen(
            viewModel: AdminHomeViewModel(
              patientRepository: patientRepository,
              appointmentRepository: appointmentRepository,
            ),
            adminAppointmentsViewModel: AdminAppointmentsViewModel(
              appointmentRepository: appointmentRepository,
              patientRepository: patientRepository,
            ),
            patientRegistryViewModel: PatientRegistryViewModel(
              patientRepository: patientRepository,
            ),
            doctorDirectoryViewModel: DoctorDirectoryViewModel(
              repository: appointmentRepository,
            ),
            doctorScheduleViewModel: DoctorScheduleViewModel(
              repository: appointmentRepository,
            ),
            appointmentViewModel: AppointmentViewModel(
              repository: appointmentRepository,
            ),
            userName: 'Admin',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationBar), findsOneWidget);
      expect(find.byType(NavigationRail), findsNothing);

      tester.view.physicalSize = const Size(700, 900);
      await tester.pump();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
    },
  );

  testWidgets(
    'E10: muestra OfflineBanner con última sincronización en portal administrativo sin conexión',
    (tester) async {
      final patientRepository = MockPatientRepository();
      final appointmentRepository = MockAppointmentRepository();
      when(() => patientRepository.getPatients(forceRefresh: false))
          .thenAnswer((_) async => [TestFixtures.patient]);
      when(() => appointmentRepository.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => appointmentRepository.getLastSyncTime())
          .thenAnswer((_) async => DateTime(2026, 8, 21, 9, 45));

      final fakeConnectivity = FakeConnectivityService(initialOnline: false);
      addTearDown(fakeConnectivity.dispose);
      final connectivityVm = ConnectivityViewModel(
        capabilities: AppCapabilities(connectivityService: fakeConnectivity),
      );
      addTearDown(connectivityVm.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: AdminHomeScreen(
            viewModel: AdminHomeViewModel(
              patientRepository: patientRepository,
              appointmentRepository: appointmentRepository,
            ),
            adminAppointmentsViewModel: AdminAppointmentsViewModel(
              appointmentRepository: appointmentRepository,
              patientRepository: patientRepository,
            ),
            patientRegistryViewModel: PatientRegistryViewModel(
              patientRepository: patientRepository,
            ),
            doctorDirectoryViewModel: DoctorDirectoryViewModel(
              repository: appointmentRepository,
            ),
            doctorScheduleViewModel: DoctorScheduleViewModel(
              repository: appointmentRepository,
            ),
            appointmentViewModel: AppointmentViewModel(
              repository: appointmentRepository,
            ),
            connectivityViewModel: connectivityVm,
            userName: 'Admin',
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
    'E11: inicia y detiene el monitoreo de conectividad en AdminHomeViewModel',
    (tester) async {
      final patientRepository = MockPatientRepository();
      final appointmentRepository = MockAppointmentRepository();
      when(
        () => patientRepository.getPatients(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.patient]);
      when(() => appointmentRepository.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => appointmentRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

      final fakeConnectivity = FakeConnectivityService(initialOnline: true);
      addTearDown(fakeConnectivity.dispose);
      final capabilities = AppCapabilities(
        connectivityService: fakeConnectivity,
      );
      final adminVm = AdminHomeViewModel(
        patientRepository: patientRepository,
        appointmentRepository: appointmentRepository,
        capabilities: capabilities,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: AdminHomeScreen(
            viewModel: adminVm,
            patientRegistryViewModel: PatientRegistryViewModel(
              patientRepository: patientRepository,
            ),
            doctorDirectoryViewModel: DoctorDirectoryViewModel(
              repository: appointmentRepository,
            ),
            doctorScheduleViewModel: DoctorScheduleViewModel(
              repository: appointmentRepository,
            ),
            appointmentViewModel: AppointmentViewModel(
              repository: appointmentRepository,
            ),
            appCapabilities: capabilities,
            userName: 'Admin',
            onLogout: () async {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      fakeConnectivity.setConnectivity(false);
      await tester.pump();
      expect(adminVm.hasNetworkConnectivity, isFalse);

      fakeConnectivity.setConnectivity(true);
      await tester.pumpAndSettle();
      expect(adminVm.hasNetworkConnectivity, isTrue);
      verify(() => patientRepository.getPatients(forceRefresh: true)).called(1);

      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      fakeConnectivity.setConnectivity(false);
      await tester.pump();
      expect(adminVm.hasNetworkConnectivity, isTrue);
    },
  );
}
