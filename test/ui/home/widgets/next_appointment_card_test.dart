import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/ui/home/widgets/next_appointment_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/pump_app.dart';

void main() {
  group('NextAppointmentCard', () {
    testWidgets('no renderiza contenido visible cuando appointment es null', (
      tester,
    ) async {
      await tester.pumpApp(
        NextAppointmentCard(
          appointment: null,
          onViewDetails: () {},
          onCancelAppointment: () {},
        ),
      );

      expect(find.text('Próximo Turno Confirmado'), findsNothing);
      expect(find.byType(SizedBox), findsOneWidget);
    });

    testWidgets(
      'no renderiza contenido visible cuando el turno está cancelado o no es próximo',
      (tester) async {
        await tester.pumpApp(
          NextAppointmentCard(
            appointment: TestFixtures.upcomingAppointment.copyWith(
              status: AppointmentStatus.cancelled,
              isUpcoming: false,
            ),
            onViewDetails: () {},
            onCancelAppointment: () {},
          ),
        );

        expect(find.text('Próximo Turno Confirmado'), findsNothing);
        expect(find.text('Dr. Roberto Gómez'), findsNothing);
        expect(find.byType(SizedBox), findsOneWidget);
      },
    );

    testWidgets(
      'renderiza datos del médico, consultorio y separa fecha/hora cuando contiene guion',
      (tester) async {
        await tester.pumpApp(
          NextAppointmentCard(
            appointment: TestFixtures.upcomingAppointment,
            onViewDetails: () {},
            onCancelAppointment: () {},
          ),
        );

        expect(find.text('Próximo Turno Confirmado'), findsOneWidget);
        expect(find.text('Hoy'), findsNothing);
        expect(find.text('Viernes, 21 de Agosto'), findsNWidgets(2));
        expect(find.text('Dr. Roberto Gómez'), findsOneWidget);
        expect(find.text('MN 145892'), findsOneWidget);
        expect(find.text('Cardiología'), findsOneWidget);
        expect(find.text('Sede Central - Consultorio 304'), findsOneWidget);
        expect(find.text('10:30 hs'), findsOneWidget);
      },
    );

    testWidgets(
      'E12: computes dynamic Hoy, Mañana and date badge from appointment.scheduledDateTime',
      (tester) async {
        const appointment = Appointment(
          id: 'turno_201',
          doctor: TestFixtures.doctor1,
          dateTime: '21 / 08 / 2026 - 14:15 HS',
          office: 'Consultorio 304',
          branch: 'Sede Central',
          status: AppointmentStatus.booked,
          isUpcoming: true,
        );

        await tester.pumpApp(
          NextAppointmentCard(
            appointment: appointment,
            clock: Clock.fixed(DateTime(2026, 8, 21, 9, 0)),
            onViewDetails: () {},
            onCancelAppointment: () {},
          ),
        );
        expect(find.text('Hoy'), findsOneWidget);

        await tester.pumpApp(
          NextAppointmentCard(
            appointment: appointment,
            clock: Clock.fixed(DateTime(2026, 8, 20, 9, 0)),
            onViewDetails: () {},
            onCancelAppointment: () {},
          ),
        );
        expect(find.text('Mañana'), findsOneWidget);

        await tester.pumpApp(
          NextAppointmentCard(
            appointment: appointment,
            clock: Clock.fixed(DateTime(2026, 8, 18, 9, 0)),
            onViewDetails: () {},
            onCancelAppointment: () {},
          ),
        );
        expect(find.text('21/08/2026'), findsOneWidget);
      },
    );

    testWidgets(
      'E12: no muestra hora fallback 10:30 hs cuando dateTime no tiene hora',
      (tester) async {
        const appointmentWithoutDash = Appointment(
          id: 'turno_200',
          doctor: TestFixtures.doctor2,
          dateTime: '25 Ago 2026',
          office: 'Consultorio 102',
          branch: 'Sede Norte',
          status: AppointmentStatus.booked,
          isUpcoming: true,
        );

        await tester.pumpApp(
          NextAppointmentCard(
            appointment: appointmentWithoutDash,
            onViewDetails: () {},
            onCancelAppointment: () {},
          ),
        );

        expect(find.text('10:30 hs'), findsNothing);
        expect(find.text('Hoy'), findsNothing);
        expect(find.text('25 Ago 2026'), findsNWidgets(2));
      },
    );

    testWidgets(
      'invoca los callbacks onViewDetails y onCancelAppointment al presionar sus botones',
      (tester) async {
        var detailsTapped = false;
        var cancelTapped = false;

        await tester.pumpApp(
          NextAppointmentCard(
            appointment: TestFixtures.upcomingAppointment,
            onViewDetails: () => detailsTapped = true,
            onCancelAppointment: () => cancelTapped = true,
          ),
        );

        await tester.tap(find.text('Ver detalles del turno'));
        await tester.pump();
        expect(detailsTapped, isTrue);

        await tester.tap(find.text('Cancelar Turno'));
        await tester.pump();
        expect(cancelTapped, isTrue);
      },
    );
  });
}
