import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Clock Abstraction (T013)', () {
    test('SystemClock retorna la fecha actual del sistema', () {
      const clock = SystemClock();
      final before = DateTime.now();
      final now = clock();
      final after = DateTime.now();

      expect(now.isAfter(before) || now.isAtSameMomentAs(before), isTrue);
      expect(now.isBefore(after) || now.isAtSameMomentAs(after), isTrue);
    });

    test('FixedClock retorna siempre la fecha fija inyectada', () {
      final fixedDate = DateTime(2026, 11, 2, 10, 30);
      final clock = Clock.fixed(fixedDate);

      expect(clock.now(), equals(fixedDate));
      expect(clock(), equals(fixedDate));
    });

    test('Clock.system y Clock.fixed funcionan correctamente', () {
      final fixed = Clock.fixed(DateTime(2025, 1, 1));
      expect(fixed.now(), equals(DateTime(2025, 1, 1)));

      const system = Clock.system;
      expect(system.now(), isA<DateTime>());
    });
  });
}
