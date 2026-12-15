import 'package:clinica_vitalis_app/ui/core/theme/app_colors.dart';
import 'package:clinica_vitalis_app/ui/core/utils/toast_helper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('showAppToast', () {
    Future<void> triggerToast(
      WidgetTester tester, {
      required String message,
      String type = 'info',
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => showAppToast(context, message, type: type),
                child: const Text('Mostrar Toast'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Mostrar Toast'));
      await tester.pump();
    }

    testWidgets(
      'muestra toast tipo info por defecto con ícono info_outline y fondo azul',
      (tester) async {
        await triggerToast(tester, message: 'Mensaje informativo');

        expect(find.text('Mensaje informativo'), findsOneWidget);
        expect(find.byIcon(Icons.info_outline), findsOneWidget);

        final snackBarContent = tester.widget<Container>(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Container),
          ),
        );
        final decoration = snackBarContent.decoration as BoxDecoration;
        expect(decoration.color, equals(const Color(0xFF0284C7)));
      },
    );

    testWidgets(
      'muestra toast tipo success con ícono check_circle_outline y fondo verde',
      (tester) async {
        await triggerToast(
          tester,
          message: 'Operación exitosa',
          type: 'success',
        );

        expect(find.text('Operación exitosa'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);

        final snackBarContent = tester.widget<Container>(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Container),
          ),
        );
        final decoration = snackBarContent.decoration as BoxDecoration;
        expect(decoration.color, equals(const Color(0xFF059669)));
      },
    );

    testWidgets(
      'muestra toast tipo warning con ícono warning_amber_rounded y fondo ámbar',
      (tester) async {
        await triggerToast(tester, message: 'Advertencia', type: 'warning');

        expect(find.text('Advertencia'), findsOneWidget);
        expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);

        final snackBarContent = tester.widget<Container>(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Container),
          ),
        );
        final decoration = snackBarContent.decoration as BoxDecoration;
        expect(decoration.color, equals(const Color(0xFFD97706)));
      },
    );

    testWidgets(
      'muestra toast tipo danger con ícono error_outline_rounded y fondo rojo',
      (tester) async {
        await triggerToast(tester, message: 'Error crítico', type: 'danger');

        expect(find.text('Error crítico'), findsOneWidget);
        expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);

        final snackBarContent = tester.widget<Container>(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Container),
          ),
        );
        final decoration = snackBarContent.decoration as BoxDecoration;
        expect(decoration.color, equals(const Color(0xFFE11D48)));
      },
    );
  });

  group('ToastHelper', () {
    testWidgets(
      'showSuccess renderiza SnackBar verde con ícono de verificación',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => ElevatedButton(
                  onPressed: () => ToastHelper.showSuccess(context, 'Éxito'),
                  child: const Text('Botón'),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Botón'));
        await tester.pump();

        expect(find.text('Éxito'), findsOneWidget);
        expect(find.byIcon(Icons.check_circle_outline), findsOneWidget);
        final container = tester.widget<Container>(
          find.descendant(
            of: find.byType(SnackBar),
            matching: find.byType(Container),
          ),
        );
        expect(
          (container.decoration as BoxDecoration).color,
          equals(AppColors.emerald600),
        );
      },
    );

    testWidgets('showError renderiza SnackBar rojo con ícono de error', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ToastHelper.showError(context, 'Fallo'),
                child: const Text('Botón'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Botón'));
      await tester.pump();

      expect(find.text('Fallo'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      final container = tester.widget<Container>(
        find.descendant(
          of: find.byType(SnackBar),
          matching: find.byType(Container),
        ),
      );
      expect(
        (container.decoration as BoxDecoration).color,
        equals(AppColors.rose600),
      );
    });

    testWidgets('showWarning renderiza SnackBar ámbar con ícono de alerta', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ToastHelper.showWarning(context, 'Cuidado'),
                child: const Text('Botón'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Botón'));
      await tester.pump();

      expect(find.text('Cuidado'), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    });

    testWidgets('showInfo renderiza SnackBar azul con ícono de información', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => ToastHelper.showInfo(context, 'Información'),
                child: const Text('Botón'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Botón'));
      await tester.pump();

      expect(find.text('Información'), findsOneWidget);
      expect(find.byIcon(Icons.info_outline), findsOneWidget);
    });
  });
}
