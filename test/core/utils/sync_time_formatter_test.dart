import 'package:clinica_vitalis_app/core/utils/sync_time_formatter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SyncTimeFormatter (T004)', () {
    test('formatea correctamente fecha y hora con padding de dos dígitos', () {
      final date1 = DateTime(2026, 11, 18, 15, 30);
      expect(
        SyncTimeFormatter.format(date1),
        equals('Última sincronización: 18/11/2026 a las 15:30 hs'),
      );

      final date2 = DateTime(2026, 5, 4, 9, 5);
      expect(
        SyncTimeFormatter.format(date2),
        equals('Última sincronización: 04/05/2026 a las 09:05 hs'),
      );

      final midnight = DateTime(2026, 1, 1, 0, 0);
      expect(
        SyncTimeFormatter.format(midnight),
        equals('Última sincronización: 01/01/2026 a las 00:00 hs'),
      );
    });
  });
}
