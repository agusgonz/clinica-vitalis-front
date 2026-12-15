import 'dart:async';

import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/ui/my_appointments/view_models/my_appointments_view_model.dart';
import 'package:clinica_vitalis_app/ui/my_appointments/widgets/my_appointments_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('MyAppointmentsModal', () {
    late MockAppointmentRepository mockRepository;
    late MyAppointmentsViewModel viewModel;

    setUp(() async {
      mockRepository = MockAppointmentRepository();
      when(() => mockRepository.getScheduledAppointments()).thenAnswer(
        (_) async => [
          TestFixtures.upcomingAppointment,
          TestFixtures.finishedAppointment,
        ],
      );

      final mockNotificationRepo = MockNotificationRepository();
      when(() => mockNotificationRepo.cancelAppointmentReminder(any()))
          .thenAnswer((_) async {});

      viewModel = MyAppointmentsViewModel(
        repository: mockRepository,
        notificationRepository: mockNotificationRepo,
      );
      await viewModel.load();
    });

    testWidgets(
      'renderiza turnos confirmados en pestaña Próximos e historial en pestaña Historial',
      (tester) async {
        await tester.pumpApp(MyAppointmentsModal(viewModel: viewModel));

        expect(find.text('Mis Turnos Agendados'), findsOneWidget);
        expect(find.text('Próximos (1)'), findsOneWidget);
        expect(find.text('Historial (1)'), findsOneWidget);

        // Upcoming tab active by default
        expect(find.text('CONFIRMADO'), findsOneWidget);
        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('Consultorio 304 - Sede Central'), findsOneWidget);
        expect(find.text('FINALIZADO'), findsNothing);

        // Switch to History tab
        await tester.tap(find.text('Historial (1)'));
        await tester.pumpAndSettle();

        expect(find.text('FINALIZADO'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsOneWidget);
        expect(find.text('CONFIRMADO'), findsNothing);
      },
    );

    testWidgets(
      'diálogo de confirmación permite cancelar turno con feedback toast',
      (tester) async {
        when(
          () => mockRepository.cancelAppointment(
            TestFixtures.upcomingAppointment.id,
          ),
        ).thenAnswer(
          (_) async => TestFixtures.upcomingAppointment.copyWith(
            status: AppointmentStatus.cancelled,
            isUpcoming: false,
          ),
        );
        when(() => mockRepository.getScheduledAppointments()).thenAnswer(
          (_) async => [
            TestFixtures.finishedAppointment,
            TestFixtures.upcomingAppointment.copyWith(
              status: AppointmentStatus.cancelled,
              isUpcoming: false,
            ),
          ],
        );

        await tester.pumpApp(MyAppointmentsModal(viewModel: viewModel));

        // Tap Cancel Appointment to open dialog
        await tester.tap(find.text('Cancelar Turno'));
        await tester.pumpAndSettle();

        expect(find.text('¿Cancelar este turno?'), findsOneWidget);
        expect(find.text('Volver'), findsOneWidget);
        expect(find.text('Sí, cancelar turno'), findsOneWidget);

        // Confirm cancellation
        await tester.tap(find.text('Sí, cancelar turno'));
        await tester.pumpAndSettle();

        verify(
          () => mockRepository.cancelAppointment(
            TestFixtures.upcomingAppointment.id,
          ),
        ).called(1);
        expect(find.text('Turno cancelado con éxito.'), findsOneWidget);
      },
    );

    testWidgets(
      'confirmation dialog shows error toast when cancelAppointment fails',
      (tester) async {
        when(
          () => mockRepository.cancelAppointment(
            TestFixtures.upcomingAppointment.id,
          ),
        ).thenThrow(Exception('Error en red'));

        await tester.pumpApp(MyAppointmentsModal(viewModel: viewModel));

        await tester.tap(find.text('Cancelar Turno'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Sí, cancelar turno'));
        await tester.pumpAndSettle();

        expect(
          find.text('No se pudo cancelar el turno. Intenta nuevamente.'),
          findsOneWidget,
        );
      },
    );

    testWidgets('diálogo de confirmación botón Volver no cancela el turno', (
      tester,
    ) async {
      await tester.pumpApp(MyAppointmentsModal(viewModel: viewModel));

      await tester.tap(find.text('Cancelar Turno'));
      await tester.pumpAndSettle();

      expect(find.text('¿Cancelar este turno?'), findsOneWidget);

      await tester.tap(find.text('Volver'));
      await tester.pumpAndSettle();

      expect(find.text('¿Cancelar este turno?'), findsNothing);
      verifyNever(() => mockRepository.cancelAppointment(any()));
    });

    testWidgets('muestra toast al descargar comprobante', (tester) async {
      await tester.pumpApp(MyAppointmentsModal(viewModel: viewModel));

      await tester.tap(find.text('Ver Comprobante'));
      await tester.pump();
      expect(find.text('Comprobante descargado'), findsOneWidget);
    });

    testWidgets('cierra el modal al presionar el botón de cerrar', (
      tester,
    ) async {
      await tester.pumpApp(
        Builder(
          builder: (context) => ElevatedButton(
            onPressed: () => showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              builder: (_) => MyAppointmentsModal(viewModel: viewModel),
            ),
            child: const Text('Ver Turnos'),
          ),
        ),
      );

      await tester.tap(find.text('Ver Turnos'));
      await tester.pumpAndSettle();
      expect(find.text('Mis Turnos Agendados'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.close));
      await tester.pumpAndSettle();
      expect(find.text('Mis Turnos Agendados'), findsNothing);
    });

    testWidgets(
      'E10: muestra spinner en loading y estado de error con Reintentar',
      (tester) async {
        final completer = Completer<List<Appointment>>();
        when(() => mockRepository.getScheduledAppointments())
            .thenAnswer((_) => completer.future);

        final loadingVm = MyAppointmentsViewModel(
          repository: mockRepository,
          notificationRepository: MockNotificationRepository(),
        );
        unawaited(loadingVm.load());

        await tester.pumpApp(MyAppointmentsModal(viewModel: loadingVm));
        expect(find.byType(CircularProgressIndicator), findsOneWidget);

        completer.completeError(Exception('Fallo de red'));
        await tester.pumpAndSettle();

        expect(find.text('Reintentar'), findsOneWidget);

        when(() => mockRepository.getScheduledAppointments())
            .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

        await tester.tap(find.text('Reintentar'));
        await tester.pumpAndSettle();

        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
      },
    );
  });
}
