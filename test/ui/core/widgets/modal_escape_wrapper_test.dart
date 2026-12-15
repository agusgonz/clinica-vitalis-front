import 'package:clinica_vitalis_app/ui/core/widgets/modal_escape_wrapper.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ModalEscapeWrapper', () {
    testWidgets('cierra el modal al presionar Escape', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  showDialog<void>(
                    context: context,
                    builder: (_) => const Dialog(
                      child: ModalEscapeWrapper(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Modal abierto'),
                        ),
                      ),
                    ),
                  );
                },
                child: const Text('Abrir modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Abrir modal'));
      await tester.pumpAndSettle();
      expect(find.text('Modal abierto'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Modal abierto'), findsNothing);
    });
  });
}
