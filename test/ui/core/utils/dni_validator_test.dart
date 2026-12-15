import 'package:clinica_vitalis_app/ui/core/utils/dni_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DniValidator', () {
    test('acepta DNI argentino válido de 7 y 8 dígitos (con o sin puntos)', () {
      expect(DniValidator.validate('1234567'), isNull);
      expect(DniValidator.validate('38492102'), isNull);
      expect(DniValidator.validate('38.492.102'), isNull);
      expect(DniValidator.validate('4.567.890'), isNull);
      expect(DniValidator.validate(' 38492102 '), isNull);

      expect(DniValidator.isValid('1234567'), isTrue);
      expect(DniValidator.isValid('38.492.102'), isTrue);
    });

    test('rechaza valores nulos o vacíos con emptyErrorMessage', () {
      expect(
        DniValidator.validate(null),
        equals(DniValidator.emptyErrorMessage),
      );
      expect(DniValidator.validate(''), equals(DniValidator.emptyErrorMessage));
      expect(
        DniValidator.validate('   '),
        equals(DniValidator.emptyErrorMessage),
      );
      expect(DniValidator.isValid(''), isFalse);
    });

    test('rechaza caracteres no numéricos o puntos mal ubicados', () {
      expect(
        DniValidator.validate('3849210A'),
        equals(DniValidator.nonNumericErrorMessage),
      );
      expect(
        DniValidator.validate('38-492-102'),
        equals(DniValidator.nonNumericErrorMessage),
      );
      expect(
        DniValidator.validate('.38492102'),
        equals(DniValidator.nonNumericErrorMessage),
      );
      expect(
        DniValidator.validate('38..492102'),
        equals(DniValidator.nonNumericErrorMessage),
      );
      expect(DniValidator.isValid('3849210A'), isFalse);
    });

    test('rechaza DNI con longitud menor a 7 o mayor a 8 dígitos', () {
      expect(
        DniValidator.validate('123456'),
        equals(DniValidator.invalidLengthErrorMessage),
      );
      expect(
        DniValidator.validate('123456789'),
        equals(DniValidator.invalidLengthErrorMessage),
      );
      expect(DniValidator.isValid('123456'), isFalse);
      expect(DniValidator.isValid('123456789'), isFalse);
    });

    test('normalize() elimina espacios y puntos separadores de miles', () {
      expect(DniValidator.normalize(' 38.492.102 '), equals('38492102'));
      expect(DniValidator.normalize('4.567.890'), equals('4567890'));
    });
  });
}
