import 'package:clinica_vitalis_app/domain/models/time_slot.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('TimeSlot', () {
    test('clasifica correctamente turnos de mañana y tarde', () {
      const morningSlot = TimeSlot(startTime: '09:00', endTime: '09:30');
      const afternoonSlot = TimeSlot(startTime: '14:30', endTime: '15:00');

      expect(morningSlot.label, equals('09:00 HS'));
      expect(morningSlot.isMorning, isTrue);
      expect(morningSlot.isAfternoon, isFalse);

      expect(afternoonSlot.label, equals('14:30 HS'));
      expect(afternoonSlot.isMorning, isFalse);
      expect(afternoonSlot.isAfternoon, isTrue);
    });

    test('copyWith preserva campos no modificados', () {
      const slot = TimeSlot(
        startTime: '10:00',
        endTime: '10:30',
        isAvailable: true,
      );
      final booked = slot.copyWith(isAvailable: false);

      expect(booked.startTime, equals('10:00'));
      expect(booked.endTime, equals('10:30'));
      expect(booked.isAvailable, isFalse);
    });

    test('igualdad y hashCode por valor', () {
      const s1 = TimeSlot(
        startTime: '11:00',
        endTime: '11:30',
        office: 'Consultorio 2',
      );
      const s2 = TimeSlot(
        startTime: '11:00',
        endTime: '11:30',
        office: 'Consultorio 2',
      );

      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
    });
  });
}
