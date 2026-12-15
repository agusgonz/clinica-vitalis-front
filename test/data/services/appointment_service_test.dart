import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/services/appointment_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AppointmentService', () {
    late AppointmentService service;

    setUp(() {
      service = AppointmentService();
    });

    test('getSpecialties retorna el catálogo de especialidades médicas de la clínica', () async {
      final specialties = await service.getSpecialties();

      expect(specialties, isNotEmpty);
      expect(
        specialties,
        containsAll([
          'Cardiología',
          'Dermatología',
          'Medicina General',
          'Pediatría',
          'Traumatología',
        ]),
      );
    });

    test('getAvailableDoctors retorna lista de médicos con matrícula, especialidades y estado activo', () async {
      final doctors = await service.getAvailableDoctors();

      expect(doctors, hasLength(4));
      expect(doctors[0]['id'], equals('doc_1'));
      expect(doctors[0]['name'], equals('Dr. Roberto Gómez'));
      expect(doctors[0]['matricula'], equals('MN 145892'));
      expect(doctors[0]['specialty'], equals('Cardiología'));
      expect(doctors[0]['specialties'], equals(['Cardiología']));
      expect(doctors[0]['is_active'], isTrue);
      expect(doctors[0]['branch'], equals('Sede Central'));
      expect(doctors[0]['photo_url'], isNotEmpty);

      expect(doctors[1]['id'], equals('doc_2'));
      expect(doctors[1]['name'], equals('Dra. Laura Páez'));
      expect(doctors[1]['matricula'], equals('MN 167431'));
      expect(
        doctors[1]['specialties'],
        equals(['Medicina General', 'Pediatría']),
      );
      expect(doctors[1]['branch'], equals('Sede Norte'));
    });

    test('getScheduledAppointments retorna turnos confirmados y finalizados con doctor completo', () async {
      final appointments = await service.getScheduledAppointments();

      expect(appointments, hasLength(2));

      final first = appointments[0];
      expect(first['id'], equals('turno_101'));
      expect(first['status'], equals('booked'));
      expect(first['is_upcoming'], isTrue);
      expect(first['office'], equals('Consultorio 304'));
      final firstDoc = first['doctor'] as Map<String, dynamic>;
      expect(firstDoc['name'], equals('Dr. Roberto Gómez'));
      expect(firstDoc['matricula'], equals('MN 145892'));

      final second = appointments[1];
      expect(second['id'], equals('turno_100'));
      expect(second['status'], equals('attended'));
      expect(second['is_upcoming'], isFalse);
      expect(second['office'], equals('Consultorio 102'));
    });

    test('createAppointment construye un nuevo turno confirmado y próximo con los datos provistos', () async {
      final payload = {
        'doctor': {
          'id': 'doc_1',
          'name': 'Dr. Roberto Gómez',
          'matricula': 'MN 145892',
          'specialty': 'Cardiología',
          'branch': 'Sede Central',
          'photo_url': 'https://example.com/doc.jpg',
        },
        'date_time': '21 / 08 / 2026 - 10:30 HS',
        'branch': 'Sede Central',
      };

      final created = await service.createAppointment(appointmentData: payload);

      expect(created['id'], startsWith('turno_'));
      expect(created['doctor'], equals(payload['doctor']));
      expect(created['date_time'], equals('21 / 08 / 2026 - 10:30 HS'));
      expect(created['office'], equals('Consultorio 304'));
      expect(created['branch'], equals('Sede Central'));
      expect(created['status'], equals('booked'));
      expect(created['is_upcoming'], isTrue);
    });

    test('getDoctorSchedules retorna agendas semanales y permite filtrar por doctorId', () async {
      final allSchedules = await service.getDoctorSchedules();
      expect(allSchedules, isNotEmpty);
      expect(allSchedules.any((s) => s['profesionalId'] == 'doc_1'), isTrue);

      final doc1Schedules = await service.getDoctorSchedules(doctorId: 'doc_1');
      expect(doc1Schedules, isNotEmpty);
      expect(doc1Schedules.every((s) => s['profesionalId'] == 'doc_1'), isTrue);
    });

    test('getAvailableTimeSlots retorna slots horarios con estado de disponibilidad', () async {
      final slots = await service.getAvailableTimeSlots(
        doctorId: 'doc_1',
        date: '2026-08-21',
      );

      expect(slots, isNotEmpty);
      expect(slots.first['horaInicio'], equals('08:30'));
      expect(slots.first['horaFin'], equals('09:00'));
      expect(slots.first['consultorio'], equals('Consultorio 304'));
      expect(slots.first['disponible'], isTrue);
      expect(slots.any((s) => s['disponible'] == false), isTrue);
    });

    test(
      'cancelAppointment cancela la cita y retorna estado cancelado',
      () async {
        final cancelled = await service.cancelAppointment(
          appointmentId: 'turno_101',
        );

        expect(cancelled['id'], equals('turno_101'));
        expect(cancelled['status'], equals('cancelled'));
        expect(cancelled['estado'], equals('cancelada'));
        expect(cancelled['cancelled_at'], isNotEmpty);
      },
    );

    test('InMemoryAppointmentService soporta rescheduleOrUpdateAppointment, conflict 409 y CRUD de profesionales', () async {
      final createdDoc = await service.createPractitioner(
        practitionerData: {
          'email': 'ana@vitalis.com',
          'password': 'Password123!',
          'licenseNumber': 'MN-777',
          'firstName': 'Ana',
          'lastName': 'Molina',
          'specialties': ['Pediatría'],
          'isActive': true,
        },
      );
      final docId = createdDoc['id'] as String;
      final fetchedDoc = await service.getPractitionerById(
        practitionerId: docId,
      );
      expect(fetchedDoc['name'], equals('Ana Molina'));

      final updatedDoc = await service.updatePractitioner(
        practitionerId: docId,
        practitionerData: {'isActive': false},
      );
      expect(updatedDoc['isActive'], isFalse);

      final firstAppt = await service.createAppointment(
        appointmentData: {
          'doctor': {'id': 'doc_1', 'name': 'Dr. Roberto Gómez'},
          'date': '2026-12-01',
          'startTime': '09:00',
          'date_time': '01/12/2026 - 09:00 hs',
        },
      );
      final secondAppt = await service.createAppointment(
        appointmentData: {
          'doctor': {'id': 'doc_1', 'name': 'Dr. Roberto Gómez'},
          'date': '2026-12-01',
          'startTime': '10:00',
          'date_time': '01/12/2026 - 10:00 hs',
        },
      );

      await expectLater(
        () => service.rescheduleOrUpdateAppointment(
          appointmentId: secondAppt['id'] as String,
          updates: {
            'practitionerId': 'doc_1',
            'date': '2026-12-01',
            'startTime': '09:00',
          },
        ),
        throwsA(isA<ConflictException>()),
      );

      final rescheduled = await service.rescheduleOrUpdateAppointment(
        appointmentId: firstAppt['id'] as String,
        updates: {
          'date': '2026-12-02',
          'startTime': '11:00',
          'office': 'Consultorio 501',
        },
      );
      expect(rescheduled['date'], equals('2026-12-02'));
      expect(rescheduled['startTime'], equals('11:00'));
      expect(rescheduled['office'], equals('Consultorio 501'));

      final availability = await service.getPractitionerAvailability(
        practitionerId: 'doc_1',
      );
      expect(availability, isNotEmpty);
    });
  });
}
