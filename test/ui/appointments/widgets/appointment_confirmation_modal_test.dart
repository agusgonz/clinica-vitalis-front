import 'package:clinica_vitalis_app/ui/appointments/view_models/appointment_view_model.dart';
import 'package:clinica_vitalis_app/ui/appointments/widgets/appointment_confirmation_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  setUpAll(() {
    registerFallbackValue(FakeDoctor());
  });

  group('AppointmentConfirmationModal', () {
    late MockAppointmentRepository mockRepository;
    late MockNotificationRepository mockNotificationRepo;
    late AppointmentViewModel viewModel;

    setUp(() {
      mockRepository = MockAppointmentRepository();
      when(() => mockRepository.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => mockRepository.getSpecialties())
          .thenAnswer((_) async => ['Cardiología']);
      when(
        () => mockRepository.getAvailableSlots(
          doctorId: any(named: 'doctorId'),
          date: any(named: 'date'),
        ),
      ).thenAnswer((_) async => const []);

      mockNotificationRepo = MockNotificationRepository();
      when(() => mockNotificationRepo.requestNotificationPermission())
          .thenAnswer((_) async => true);
      when(
        () => mockNotificationRepo.scheduleAppointmentReminder(
          appointmentId: any(named: 'appointmentId'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async => true);

      viewModel = AppointmentViewModel(
        repository: mockRepository,
        notificationRepository: mockNotificationRepo,
      );
      viewModel.selectSpecialty('Cardiología');
      viewModel.selectDoctor(TestFixtures.doctor1);
      viewModel.selectDate(DateTime(2026, 8, 21));
      viewModel.selectTime('09:00 HS');
    });

    testWidgets(
      'renderiza resumen detallado con médico, matrícula, fecha, horario y consultorio',
      (tester) async {
        await tester.pumpApp(
          AppointmentConfirmationModal(
            viewModel: viewModel,
            office: 'Consultorio 101',
            branch: 'Sede Central',
          ),
        );

        expect(find.text('Resumen de Turno'), findsOneWidget);
        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('MN 145892'), findsOneWidget);
        expect(find.text('Cardiología'), findsOneWidget);
        expect(find.text('21 / 08 / 2026'), findsOneWidget);
        expect(find.text('09:00 HS'), findsOneWidget);
        expect(find.text('Consultorio 101 - Sede Central'), findsOneWidget);
        expect(find.text('Modificar'), findsOneWidget);
        expect(find.text('Confirmar Reserva'), findsOneWidget);
      },
    );

    testWidgets('botón Modificar cierra el modal devolviendo false', (
      tester,
    ) async {
      bool? result;

      await tester.pumpApp(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await AppointmentConfirmationModal.show(
                context,
                viewModel: viewModel,
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Modificar'));
      await tester.pumpAndSettle();

      expect(result, isFalse);
      verifyNever(
        () => mockRepository.bookAppointment(
          doctor: any(named: 'doctor'),
          dateTime: any(named: 'dateTime'),
          patientId: any(named: 'patientId'),
          reason: any(named: 'reason'),
        ),
      );
    });

    testWidgets(
      'botón Confirmar Reserva agenda el turno y cierra devolviendo true',
      (tester) async {
        when(
          () => mockRepository.bookAppointment(
            doctor: any(named: 'doctor'),
            dateTime: any(named: 'dateTime'),
            patientId: any(named: 'patientId'),
            reason: any(named: 'reason'),
          ),
        ).thenAnswer((_) async => TestFixtures.upcomingAppointment);

        bool? result;

        await tester.pumpApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await AppointmentConfirmationModal.show(
                  context,
                  viewModel: viewModel,
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        );

        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirmar Reserva'));
        await tester.pumpAndSettle();

        expect(result, isTrue);
        verify(
          () => mockRepository.bookAppointment(
            doctor: TestFixtures.doctor1,
            dateTime: '21 / 08 / 2026 - 09:00 HS',
            patientId: any(named: 'patientId'),
            reason: any(named: 'reason'),
          ),
        ).called(1);
      },
    );

    testWidgets('muestra toast de error cuando falla el agendamiento', (
      tester,
    ) async {
      when(
        () => mockRepository.bookAppointment(
          doctor: any(named: 'doctor'),
          dateTime: any(named: 'dateTime'),
          patientId: any(named: 'patientId'),
          reason: any(named: 'reason'),
        ),
      ).thenThrow(Exception('Error de servidor'));

      bool? result;

      await tester.pumpApp(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () async {
              result = await AppointmentConfirmationModal.show(
                context,
                viewModel: viewModel,
              );
            },
            child: const Text('Abrir'),
          ),
        ),
      );

      await tester.tap(find.text('Abrir'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Confirmar Reserva'));
      await tester.pumpAndSettle();

      expect(result, isFalse);
      expect(
        find.text(
          'No se pudo agendar el turno. Por favor verifica la disponibilidad.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'deshabilita el botón Confirmar Reserva cuando canPerformMutations es false (offline)',
      (tester) async {
        await tester.pumpApp(
          AppointmentConfirmationModal(
            viewModel: viewModel,
            canPerformMutations: false,
          ),
        );

        final elevatorButton = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Confirmar Reserva'),
        );
        expect(elevatorButton.onPressed, isNull);
      },
    );

    testWidgets(
      'C07: solicita permiso de notificación tras confirmar y devuelve true aunque el usuario lo rechace',
      (tester) async {
        when(() => mockNotificationRepo.areNotificationsEnabled())
            .thenAnswer((_) async => false);
        when(() => mockNotificationRepo.requestNotificationPermission())
            .thenAnswer((_) async => false);
        when(
          () => mockRepository.bookAppointment(
            doctor: any(named: 'doctor'),
            dateTime: any(named: 'dateTime'),
            patientId: any(named: 'patientId'),
            reason: any(named: 'reason'),
          ),
        ).thenAnswer((_) async => TestFixtures.upcomingAppointment);

        bool? result;

        await tester.pumpApp(
          Builder(
            builder: (context) => ElevatedButton(
              onPressed: () async {
                result = await AppointmentConfirmationModal.show(
                  context,
                  viewModel: viewModel,
                );
              },
              child: const Text('Abrir'),
            ),
          ),
        );

        await tester.tap(find.text('Abrir'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Confirmar Reserva'));
        await tester.pumpAndSettle();

        expect(result, isTrue);
        expect(viewModel.lastReminderPermissionGranted, isFalse);
        verify(() => mockNotificationRepo.requestNotificationPermission())
            .called(1);
      },
    );
  });
}
