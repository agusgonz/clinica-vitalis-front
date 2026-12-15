import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppointmentStatus', () {
    test('contiene exactamente los estados booked, cancelled y attended', () {
      expect(
        AppointmentStatus.values,
        containsAll([
          AppointmentStatus.booked,
          AppointmentStatus.cancelled,
          AppointmentStatus.attended,
        ]),
      );
      expect(AppointmentStatus.values, hasLength(3));
    });

    test(
      'fromJson mapea los estados de swagger booked, cancelled y attended',
      () {
        final booked = Appointment.fromJson({'id': 'a1', 'status': 'booked'});
        final attended = Appointment.fromJson({
          'id': 'a2',
          'status': 'attended',
        });
        final cancelled = Appointment.fromJson({
          'id': 'a3',
          'status': 'cancelled',
        });

        expect(booked.status, equals(AppointmentStatus.booked));
        expect(booked.isUpcoming, isTrue);
        expect(attended.status, equals(AppointmentStatus.attended));
        expect(attended.isUpcoming, isFalse);
        expect(cancelled.status, equals(AppointmentStatus.cancelled));
        expect(cancelled.isUpcoming, isFalse);
      },
    );
  });

  group('Appointment', () {
    const doctor = Doctor(
      id: 'doc_1',
      name: 'Dr. Roberto Gómez',
      specialty: 'Cardiología',
      branch: 'Sede Central',
      photoUrl: 'https://example.com/doc.jpg',
    );

    test(
      'debe asignar valores por defecto a patientId, reason e isUpcoming',
      () {
        const appointment = Appointment(
          id: 'turno_1',
          doctor: doctor,
          dateTime: '10 Jul 2026',
          office: 'Consultorio 102',
          branch: 'Sede Central',
          status: AppointmentStatus.attended,
        );

        expect(appointment.id, equals('turno_1'));
        expect(appointment.doctor, same(doctor));
        expect(appointment.patientId, equals('pac_123'));
        expect(appointment.reason, equals('Consulta Médica'));
        expect(appointment.dateTime, equals('10 Jul 2026'));
        expect(appointment.office, equals('Consultorio 102'));
        expect(appointment.branch, equals('Sede Central'));
        expect(appointment.status, equals(AppointmentStatus.attended));
        expect(appointment.isUpcoming, isFalse);
      },
    );

    test('debe respetar patientId, reason e isUpcoming cuando se pasan explícitamente', () {
      const appointment = Appointment(
        id: 'turno_2',
        doctor: doctor,
        patientId: 'pac_999',
        reason: 'Control anual cardiológico',
        dateTime: 'Viernes, 21 de Agosto - 10:30 hs',
        office: 'Consultorio 304',
        branch: 'Sede Central',
        status: AppointmentStatus.booked,
        isUpcoming: true,
      );

      expect(appointment.patientId, equals('pac_999'));
      expect(appointment.reason, equals('Control anual cardiológico'));
      expect(appointment.status, equals(AppointmentStatus.booked));
      expect(appointment.isUpcoming, isTrue);
    });

    test('copyWith preserva campos no modificados', () {
      const appointment = Appointment(
        id: 'turno_3',
        doctor: doctor,
        dateTime: '15 Ago 2026',
        office: 'Consultorio 201',
        branch: 'Sede Norte',
        status: AppointmentStatus.booked,
      );

      final cancelled = appointment.copyWith(
        status: AppointmentStatus.cancelled,
      );

      expect(cancelled.id, equals('turno_3'));
      expect(cancelled.status, equals(AppointmentStatus.cancelled));
      expect(cancelled.office, equals('Consultorio 201'));
    });

    test('igualdad y hashCode por valor', () {
      const a1 = Appointment(
        id: 'turno_1',
        doctor: doctor,
        dateTime: '10 Jul 2026',
        office: 'Consultorio 102',
        branch: 'Sede Central',
        status: AppointmentStatus.attended,
      );
      const a2 = Appointment(
        id: 'turno_1',
        doctor: doctor,
        dateTime: '10 Jul 2026',
        office: 'Consultorio 102',
        branch: 'Sede Central',
        status: AppointmentStatus.attended,
      );

      expect(a1, equals(a2));
      expect(a1.hashCode, equals(a2.hashCode));
    });

    test(
      'scheduledDateTime parse and reminderDate calculation (24h before)',
      () {
        const appointment = Appointment(
          id: 'turno_4',
          doctor: doctor,
          dateTime: '21 / 08 / 2026 - 15:00 HS',
          office: 'Consultorio 101',
          branch: 'Sede Central',
          status: AppointmentStatus.booked,
        );

        final fh = appointment.scheduledDateTime;
        expect(fh, isNotNull);
        expect(fh!.year, equals(2026));
        expect(fh.month, equals(8));
        expect(fh.day, equals(21));
        expect(fh.hour, equals(15));
        expect(fh.minute, equals(0));

        final reminder = appointment.reminderDate;
        expect(reminder, isNotNull);
        expect(
          reminder!.day,
          equals(20),
        ); // 24 hours before 21st at 15:00 is 20th at 15:00
        expect(reminder.hour, equals(15));
      },
    );
  });
}
