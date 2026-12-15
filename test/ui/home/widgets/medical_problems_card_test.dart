import 'package:clinica_vitalis_app/ui/home/widgets/medical_problems_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('MedicalProblemsCard', () {
    testWidgets(
      'renderiza estado vacío cuando la lista de problemas está vacía',
      (tester) async {
        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: MedicalProblemsCard(problems: [])),
          ),
        );

        expect(find.text('PROBLEMAS MÉDICOS Y ANTECEDENTES'), findsOneWidget);
        expect(find.text('Sin problemas médicos registrados'), findsOneWidget);
        expect(
          find.text('No posees diagnósticos activos ni antecedentes cargados.'),
          findsOneWidget,
        );
        expect(find.text('Ver Todo'), findsNothing);
      },
    );

    testWidgets(
      'renderiza lista de problemas médicos con categorías y botón Ver Todo',
      (tester) async {
        var viewAllTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MedicalProblemsCard(
                problems: TestFixtures.medicalProblems,
                onViewAll: () => viewAllTapped = true,
              ),
            ),
          ),
        );

        expect(find.text('PROBLEMAS MÉDICOS Y ANTECEDENTES'), findsOneWidget);
        expect(find.text('Ver Todo'), findsOneWidget);

        expect(find.text('Hipertensión Arterial Primaria'), findsOneWidget);
        expect(find.text('Crónico'), findsOneWidget);

        expect(find.text('Rinitis Alérgica Estacional'), findsOneWidget);
        expect(find.text('Agudo'), findsOneWidget);

        expect(find.text('Fractura de Clavícula Izquierda'), findsOneWidget);
        expect(find.text('Antecedente'), findsOneWidget);

        await tester.tap(find.text('Ver Todo'));
        expect(viewAllTapped, isTrue);
      },
    );
  });
}
