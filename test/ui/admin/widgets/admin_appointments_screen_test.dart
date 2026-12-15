import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/ui/admin/view_models/admin_appointments_view_model.dart';
import 'package:clinica_vitalis_app/ui/admin/widgets/admin_appointments_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(FakeDoctor());
  });

  group('AdminAppointmentsScreen', () {
    late MockAppointmentRepository mockAppointmentRepo;
    late MockPatientRepository mockPatientRepo;
    late AdminAppointmentsViewModel viewModel;

    const appt1 = Appointment(
      id: 'app_1',
      doctor: TestFixtures.doctor1,
      patientId: 'pac_123',
      dateTime: '21 / 08 / 2026 - 09:00 HS',
      office: 'Consultorio 1',
      branch: 'Sede Central',
      reason: 'Control Cardiológico',
      status: AppointmentStatus.booked,
      isUpcoming: true,
    );
    const appt2 = Appointment(
      id: 'app_2',
      doctor: TestFixtures.doctor2,
      patientId: 'pac_999',
      dateTime: '22 / 08 / 2026 - 15:00 HS',
      office: 'Consultorio 4',
      branch: 'Sede Norte',
      reason: 'Consulta Dermatológica',
      status: AppointmentStatus.attended,
      isUpcoming: false,
    );

    setUp(() {
      mockAppointmentRepo = MockAppointmentRepository();
      mockPatientRepo = MockPatientRepository();
      when(
        () => mockAppointmentRepo.getScheduledAppointments(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [appt1, appt2]);
      when(
        () => mockAppointmentRepo.getAvailableDoctors(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(
        () => mockPatientRepo.getPatients(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.patient]);

      viewModel = AdminAppointmentsViewModel(
        appointmentRepository: mockAppointmentRepo,
        patientRepository: mockPatientRepo,
        clock: Clock.fixed(DateTime(2026, 8, 21, 10, 0)),
      );
    });

    testWidgets(
      'D05: renderiza grilla horaria por profesional/consultorio y permite alternar a calendario semanal',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1100, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpApp(AdminAppointmentsScreen(viewModel: viewModel));
        await tester.pumpAndSettle();

        expect(find.text('Agenda de turnos'), findsOneWidget);
        expect(find.text('Monitor integral en tiempo real'), findsOneWidget);
        expect(find.text('09:00'), findsAtLeast(1));
        expect(find.text('Consultorio 1'), findsOneWidget);
        expect(find.text('María González'), findsOneWidget);

        await tester.tap(find.text('Calendario semanal'));
        await tester.pumpAndSettle();

        expect(find.textContaining('Semana '), findsOneWidget);
        expect(find.text('María González'), findsOneWidget);
        expect(find.text('Paciente pac_999'), findsOneWidget);
      },
    );

    testWidgets('D05: aplica filtros por paciente, profesional y estado', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1100, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpApp(AdminAppointmentsScreen(viewModel: viewModel));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'Paciente'),
        'María',
      );
      await tester.pumpAndSettle();

      expect(find.text('María González'), findsOneWidget);
      expect(find.text('Paciente pac_999'), findsNothing);

      await tester.tap(find.text('Limpiar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('Paciente pac_999'), findsOneWidget);

      await tester.tap(find.byKey(const Key('admin_status_filter_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Atendido').last);
      await tester.pumpAndSettle();

      expect(find.text('María González'), findsNothing);
      expect(find.text('Paciente pac_999'), findsOneWidget);
    });

    testWidgets(
      'D06: reprograma turno con diálogo de confirmación y muestra conflicto 409',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1100, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        when(
          () => mockAppointmentRepo.rescheduleAppointment(
            appointmentId: 'app_1',
            date: '2026-08-21',
            startTime: '11:30',
            endTime: any(named: 'endTime'),
            practitionerId: 'doc_1',
            office: 'Consultorio 2',
            specialty: any(named: 'specialty'),
          ),
        ).thenThrow(
          const ConflictException(
            message: 'Conflicto 409: el horario ya se encuentra ocupado.',
          ),
        );

        await tester.pumpApp(AdminAppointmentsScreen(viewModel: viewModel));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Reprogramar turno'));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Horario (HH:mm)'),
          '11:30',
        );
        await tester.enterText(
          find.widgetWithText(TextFormField, 'Consultorio'),
          'Consultorio 2',
        );

        await tester.tap(find.text('Reprogramar'));
        await tester.pumpAndSettle();

        expect(find.text('Confirmar reprogramación'), findsOneWidget);
        await tester.tap(find.text('Confirmar'));
        await tester.pumpAndSettle();

        expect(
          find.text('Conflicto 409: el horario ya se encuentra ocupado.'),
          findsAtLeast(1),
        );

        final rescheduled = appt1.copyWith(
          dateTime: '21 / 08 / 2026 - 12:00 HS',
          office: 'Consultorio 2',
        );
        when(
          () => mockAppointmentRepo.rescheduleAppointment(
            appointmentId: 'app_1',
            date: '2026-08-21',
            startTime: '12:00',
            endTime: any(named: 'endTime'),
            practitionerId: 'doc_1',
            office: 'Consultorio 2',
            specialty: any(named: 'specialty'),
          ),
        ).thenAnswer((_) async => rescheduled);

        await tester.enterText(
          find.widgetWithText(TextFormField, 'Horario (HH:mm)'),
          '12:00',
        );
        await tester.tap(find.text('Reprogramar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Confirmar'));
        await tester.pumpAndSettle();

        expect(find.text('Turno reprogramado correctamente.'), findsOneWidget);
        expect(find.text('12:00'), findsAtLeast(1));
      },
    );

    testWidgets(
      'D06: cancela turno administrativamente con confirmación y registra turno manual en mostrador',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1100, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final cancelled = appt1.copyWith(
          status: AppointmentStatus.cancelled,
          isUpcoming: false,
        );
        when(() => mockAppointmentRepo.cancelAppointment('app_1'))
            .thenAnswer((_) async => cancelled);

        const counterCreated = Appointment(
          id: 'app_counter',
          doctor: TestFixtures.doctor1,
          patientId: 'pac_123',
          dateTime: '22 / 08 / 2026 - 10:00 HS',
          office: 'Consultorio 1',
          branch: 'Sede Central',
          status: AppointmentStatus.booked,
          isUpcoming: true,
        );
        when(
          () => mockAppointmentRepo.bookAppointment(
            doctor: any(named: 'doctor'),
            dateTime: any(named: 'dateTime'),
            patientId: 'pac_123',
            reason: any(named: 'reason'),
          ),
        ).thenAnswer((_) async => counterCreated);

        await tester.pumpApp(AdminAppointmentsScreen(viewModel: viewModel));
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Cancelar turno'));
        await tester.pumpAndSettle();
        expect(find.text('Confirmar cancelación'), findsOneWidget);

        await tester.tap(find.text('Confirmar cancelación'));
        await tester.pumpAndSettle();

        verify(() => mockAppointmentRepo.cancelAppointment('app_1')).called(1);
        expect(
          find.text('Turno cancelado administrativamente.'),
          findsOneWidget,
        );

        await tester.tap(find.byKey(const Key('admin_counter_book_button')));
        await tester.pumpAndSettle();
        expect(find.text('Nuevo turno en mostrador'), findsOneWidget);

        await tester.tap(find.text('Confirmar turno'));
        await tester.pumpAndSettle();

        verify(
          () => mockAppointmentRepo.bookAppointment(
            doctor: any(named: 'doctor'),
            dateTime: any(named: 'dateTime'),
            patientId: 'pac_123',
            reason: any(named: 'reason'),
          ),
        ).called(1);
        expect(find.text('Turno registrado en mostrador.'), findsOneWidget);
      },
    );
  });
}
