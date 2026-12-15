import 'package:clinica_vitalis_app/domain/models/patient.dart';
import 'package:clinica_vitalis_app/ui/home/widgets/clinic_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/pump_app.dart';

void main() {
  group('ClinicHeader', () {
    testWidgets(
      'renderiza el primer nombre del paciente, DNI, plan y barra de búsqueda conectada si se provee callback',
      (tester) async {
        String? capturedQuery;
        const patient = Patient(
          id: 'pac_1',
          name: 'Carlos Rodríguez',
          dni: '40.111.222',
          plan: 'Plan Swiss Medical',
          photoUrl: 'https://example.com/carlos.jpg',
          metrics: [],
        );

        await tester.pumpApp(
          ClinicHeader(
            patient: patient,
            onToggleNotifications: () {},
            onSearchChanged: (value) => capturedQuery = value,
          ),
        );

        expect(find.text('¡Hola, Carlos!'), findsOneWidget);
        expect(
          find.text('DNI: 40.111.222 • Plan Swiss Medical'),
          findsOneWidget,
        );
        final searchField = find.widgetWithText(
          TextField,
          'Buscar médico, especialidad o estudio...',
        );
        expect(searchField, findsOneWidget);
        await tester.enterText(searchField, 'Cardio');
        expect(capturedQuery, equals('Cardio'));
      },
    );

    testWidgets(
      'E12: cuando patient es null no muestra datos personales fallback ni buscador inactivo',
      (tester) async {
        await tester.pumpApp(
          ClinicHeader(patient: null, onToggleNotifications: () {}),
        );

        expect(find.text('¡Hola!'), findsOneWidget);
        expect(find.text('¡Hola, María!'), findsNothing);
        expect(find.textContaining('38.492.102'), findsNothing);
        expect(find.textContaining('Plan OSDE 310'), findsNothing);
        expect(find.byType(TextField), findsNothing);
      },
    );

    testWidgets(
      'muestra el badge con el conteo de notificaciones no leídas cuando unreadCount > 0',
      (tester) async {
        await tester.pumpApp(
          ClinicHeader(
            patient: null,
            unreadCount: 3,
            onToggleNotifications: () {},
          ),
        );

        expect(find.text('3'), findsOneWidget);
      },
    );

    testWidgets('oculta el badge de conteo cuando unreadCount es 0', (
      tester,
    ) async {
      await tester.pumpApp(
        ClinicHeader(
          patient: null,
          unreadCount: 0,
          onToggleNotifications: () {},
        ),
      );

      expect(find.text('0'), findsNothing);
    });

    testWidgets(
      'ejecuta onToggleNotifications al tocar el ícono de notificaciones',
      (tester) async {
        var toggled = false;

        await tester.pumpApp(
          ClinicHeader(
            patient: null,
            onToggleNotifications: () => toggled = true,
          ),
        );

        await tester.tap(find.byIcon(Icons.notifications_none_rounded));
        await tester.pump();

        expect(toggled, isTrue);
      },
    );

    testWidgets(
      'no muestra botón de llamada de emergencia por regla de negocio',
      (tester) async {
        await tester.pumpApp(
          ClinicHeader(patient: null, onToggleNotifications: () {}),
        );

        expect(find.byIcon(Icons.phone_in_talk_rounded), findsNothing);
        expect(
          find.text('Llamando a Emergencias: 0800-999-0000'),
          findsNothing,
        );
      },
    );
  });
}
