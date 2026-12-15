import 'package:clinica_vitalis_app/ui/core/theme/app_colors.dart';
import 'package:clinica_vitalis_app/ui/home/widgets/quick_actions_grid.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  group('QuickActionsGrid', () {
    testWidgets(
      'renderiza las 4 tarjetas de acción rápida y el badge dinámico de turnos activos',
      (tester) async {
        await tester.pumpApp(
          QuickActionsGrid(
            activeAppointmentsCount: 1,
            onBookAppointment: () {},
            onViewAppointments: () {},
            onMedicalHistory: () {},
            onSettings: () {},
          ),
        );

        final headerText = tester.widget<Text>(
          find.text('¿QUÉ DESEAS REALIZAR?'),
        );
        expect(headerText.style?.color, equals(AppColors.slate600));
        expect(find.text('Pedir Turno'), findsOneWidget);
        expect(find.text('Reserva online en 3 pasos'), findsOneWidget);
        expect(find.text('Ver Tus Turnos'), findsOneWidget);
        expect(find.text('1 Activo'), findsOneWidget);
        expect(find.text('Historia Clínica'), findsOneWidget);
        expect(
          find.text('Consultas, diagnósticos e indicaciones'),
          findsOneWidget,
        );
        expect(find.text('Configuración'), findsOneWidget);

        await tester.pumpApp(
          QuickActionsGrid(
            activeAppointmentsCount: 0,
            onBookAppointment: () {},
            onViewAppointments: () {},
            onMedicalHistory: () {},
            onSettings: () {},
          ),
        );
        expect(find.text('1 Activo'), findsNothing);

        await tester.pumpApp(
          QuickActionsGrid(
            activeAppointmentsCount: 3,
            onBookAppointment: () {},
            onViewAppointments: () {},
            onMedicalHistory: () {},
            onSettings: () {},
          ),
        );
        expect(find.text('3 Activos'), findsOneWidget);
      },
    );

    testWidgets(
      'asigna colores de fondo diferenciados a cada botón para accesibilidad de adultos mayores',
      (tester) async {
        await tester.pumpApp(
          QuickActionsGrid(
            onBookAppointment: () {},
            onViewAppointments: () {},
            onMedicalHistory: () {},
            onSettings: () {},
          ),
        );

        final cards = tester
            .widgetList<QuickActionCard>(find.byType(QuickActionCard))
            .toList();
        expect(cards, hasLength(4));

        // Book Appointment
        expect(cards[0].title, equals('Pedir Turno'));
        expect(cards[0].cardBgColor, equals(AppColors.skybrand100));

        // View Your Appointments
        expect(cards[1].title, equals('Ver Tus Turnos'));
        expect(cards[1].cardBgColor, equals(AppColors.emerald100));

        // Medical History
        expect(cards[2].title, equals('Historia Clínica'));
        expect(cards[2].cardBgColor, equals(AppColors.skybrand50));

        // Settings
        expect(cards[3].title, equals('Configuración'));
        expect(cards[3].cardBgColor, equals(AppColors.slate100));
      },
    );

    testWidgets('ejecuta el callback correspondiente al tocar cada tarjeta', (
      tester,
    ) async {
      var booked = false;
      var viewedAppointments = false;
      var openedHistory = false;
      var openedSettings = false;

      await tester.pumpApp(
        QuickActionsGrid(
          onBookAppointment: () => booked = true,
          onViewAppointments: () => viewedAppointments = true,
          onMedicalHistory: () => openedHistory = true,
          onSettings: () => openedSettings = true,
        ),
      );

      await tester.tap(find.text('Pedir Turno'));
      expect(booked, isTrue);

      await tester.tap(find.text('Ver Tus Turnos'));
      expect(viewedAppointments, isTrue);

      await tester.tap(find.text('Historia Clínica'));
      expect(openedHistory, isTrue);

      await tester.tap(find.text('Configuración'));
      expect(openedSettings, isTrue);
    });
  });
}
