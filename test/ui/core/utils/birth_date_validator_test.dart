import 'package:clinica_vitalis_app/ui/core/utils/birth_date_validator.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('BirthDateValidator', () {
    final fixedNow = DateTime(2026, 11, 22);

    test('rejects empty input', () {
      expect(
        BirthDateValidator.validate('', now: fixedNow),
        equals(BirthDateValidator.emptyErrorMessage),
      );
      expect(
        BirthDateValidator.validate('   ', now: fixedNow),
        equals(BirthDateValidator.emptyErrorMessage),
      );
    });

    test('rejects unsupported formats', () {
      expect(
        BirthDateValidator.validate('10052004', now: fixedNow),
        equals(BirthDateValidator.invalidFormatErrorMessage),
      );
      expect(
        BirthDateValidator.validate('ab/cd/efgh', now: fixedNow),
        equals(BirthDateValidator.invalidFormatErrorMessage),
      );
    });

    test('rejects impossible calendar dates and future dates', () {
      expect(
        BirthDateValidator.validate('31/02/2004', now: fixedNow),
        equals(BirthDateValidator.invalidDateErrorMessage),
      );
      expect(
        BirthDateValidator.validate('31/04/2004', now: fixedNow),
        equals(BirthDateValidator.invalidDateErrorMessage),
      );
      expect(
        BirthDateValidator.validate('23/11/2026', now: fixedNow),
        equals(BirthDateValidator.invalidDateErrorMessage),
      );
      expect(
        BirthDateValidator.validate('10/05/1890', now: fixedNow),
        equals(BirthDateValidator.invalidDateErrorMessage),
      );
    });

    test('accepts valid DD/MM/AAAA, DD-MM-AAAA, and AAAA-MM-DD dates', () {
      expect(BirthDateValidator.validate('10/05/2004', now: fixedNow), isNull);
      expect(BirthDateValidator.validate('10-05-2004', now: fixedNow), isNull);
      expect(BirthDateValidator.validate('2004-05-10', now: fixedNow), isNull);
      expect(
        BirthDateValidator.parse('29/02/2004', now: fixedNow),
        equals(DateTime(2004, 2, 29)),
      );
    });
  });
}
