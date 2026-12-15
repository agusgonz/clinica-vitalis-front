import 'package:clinica_vitalis_app/domain/models/medical_document.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DocumentType', () {
    test('contiene los tipos report, labTest y prescription', () {
      expect(
        DocumentType.values,
        containsAll([
          DocumentType.report,
          DocumentType.labTest,
          DocumentType.prescription,
        ]),
      );
      expect(DocumentType.values, hasLength(3));
    });
  });

  group('MedicalDocument', () {
    test('debe instanciar correctamente todos los campos del documento', () {
      const document = MedicalDocument(
        id: 'hist_1',
        title: 'Informe de Consulta General',
        subtitle: 'Atendido por Dra. Paez • 10/07/2026',
        type: DocumentType.report,
        date: '10/07/2026',
        buttonLabel: 'Ver',
      );

      expect(document.id, equals('hist_1'));
      expect(document.title, equals('Informe de Consulta General'));
      expect(document.subtitle, equals('Atendido por Dra. Paez • 10/07/2026'));
      expect(document.type, equals(DocumentType.report));
      expect(document.date, equals('10/07/2026'));
      expect(document.buttonLabel, equals('Ver'));
    });
  });
}
