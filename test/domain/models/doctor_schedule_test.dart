import 'package:clinica_vitalis_app/domain/models/doctor_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DoctorSchedule', () {
    test('instancia correctamente con valores por defecto', () {
      const schedule = DoctorSchedule(
        id: 'sch_1',
        doctorId: 'doc_1',
        dayOfWeek: 1, // Lunes
        startTime: '08:00',
        endTime: '13:00',
      );

      expect(schedule.id, equals('sch_1'));
      expect(schedule.doctorId, equals('doc_1'));
      expect(schedule.dayOfWeek, equals(1));
      expect(schedule.startTime, equals('08:00'));
      expect(schedule.endTime, equals('13:00'));
      expect(schedule.slotDurationMinutes, equals(30));
      expect(schedule.office, equals('Consultorio 1'));
      expect(schedule.isActive, isTrue);
    });

    test('copyWith preserva campos no modificados', () {
      const schedule = DoctorSchedule(
        id: 'sch_1',
        doctorId: 'doc_1',
        dayOfWeek: 2,
        startTime: '14:00',
        endTime: '18:00',
      );

      final updated = schedule.copyWith(
        office: 'Consultorio 5',
        slotDurationMinutes: 20,
      );

      expect(updated.id, equals('sch_1'));
      expect(updated.dayOfWeek, equals(2));
      expect(updated.office, equals('Consultorio 5'));
      expect(updated.slotDurationMinutes, equals(20));
    });

    test('igualdad y hashCode por valor', () {
      const s1 = DoctorSchedule(
        id: 'sch_1',
        doctorId: 'doc_1',
        dayOfWeek: 3,
        startTime: '09:00',
        endTime: '12:00',
      );
      const s2 = DoctorSchedule(
        id: 'sch_1',
        doctorId: 'doc_1',
        dayOfWeek: 3,
        startTime: '09:00',
        endTime: '12:00',
      );

      expect(s1, equals(s2));
      expect(s1.hashCode, equals(s2.hashCode));
    });
  });
}
