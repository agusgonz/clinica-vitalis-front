import 'package:clinica_vitalis_app/domain/models/clinical_encounter.dart';
import 'package:clinica_vitalis_app/ui/home/widgets/latest_encounter_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('LatestEncounterCard', () {
    testWidgets('renderiza estado vacío cuando encounter es null', (
      tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: LatestEncounterCard(encounter: null)),
        ),
      );

      expect(find.text('ÚLTIMA CONSULTA Y FORMULARIOS'), findsOneWidget);
      expect(find.text('Sin consultas previas registradas'), findsOneWidget);
      expect(
        find.text(
          'Los signos vitales y evoluciones médicas se cargarán al asistir a una consulta.',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'renderiza datos del encuentro, signos vitales y evolución SOAP sin etiquetas internas',
      (tester) async {
        final encounter = TestFixtures.encounter;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(body: LatestEncounterCard(encounter: encounter)),
          ),
        );

        expect(find.text('ÚLTIMA CONSULTA Y FORMULARIOS'), findsOneWidget);
        expect(find.text('10/07/2026'), findsOneWidget);
        expect(find.text('Dra. Laura Paez'), findsOneWidget);
        expect(
          find.text(
            'Medicina General • Control de rutina y seguimiento de hipertensión',
          ),
          findsOneWidget,
        );

        // Vital Signs
        expect(find.text('SIGNOS VITALES'), findsOneWidget);
        expect(find.textContaining('FORMVITALS'), findsNothing);
        expect(find.text('120/80 mmHg'), findsOneWidget);
        expect(find.text('68.5 kg'), findsOneWidget);
        expect(find.text('36.5 °C'), findsOneWidget);

        // SOAP
        expect(find.text('Evolución e Indicaciones'), findsOneWidget);
        expect(find.textContaining('FormSOAP'), findsNothing);
        expect(
          find.textContaining('Hipertensión arterial esencial'),
          findsOneWidget,
        );
        expect(find.textContaining('Enalapril 10mg diario'), findsOneWidget);
      },
    );

    testWidgets(
      'no muestra valores 0/0 cuando la consulta aún no tiene signos vitales ni SOAP',
      (tester) async {
        final partialEncounter = ClinicalEncounter(
          id: 'enc_partial',
          doctorName: 'Dr. Roberto Gómez',
          specialty: 'Cardiología',
          reason: 'Evaluación inicial',
          date: DateTime(2026, 8, 1),
          vitals: const FormVitals(
            systolicPressure: 0,
            diastolicPressure: 0,
            weight: 0,
            temperature: 0,
          ),
          soap: const FormSoap(
            subjective: '',
            objective: '',
            assessment: '',
            plan: '',
          ),
          hasVitals: false,
          hasSoap: false,
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: LatestEncounterCard(encounter: partialEncounter),
            ),
          ),
        );

        expect(find.text('0/0 mmHg'), findsNothing);
        expect(
          find.text('Signos vitales aún no registrados en esta consulta.'),
          findsOneWidget,
        );
        expect(
          find.text('Evolución clínica pendiente de registro.'),
          findsOneWidget,
        );
      },
    );
  });
}
