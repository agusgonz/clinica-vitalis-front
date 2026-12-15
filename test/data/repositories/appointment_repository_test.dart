import 'package:clinica_vitalis_app/data/repositories/appointment_repository.dart';
import 'package:clinica_vitalis_app/data/services/patient_encrypted_storage.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:clinica_vitalis_app/domain/models/doctor_schedule.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  group('AppointmentRepository', () {
    late MockAppointmentService mockService;
    late AppointmentRepository repository;

    final rawDoctors = [
      {
        'id': 'doc_1',
        'name': 'Dr. Roberto Gómez',
        'specialty': 'Cardiología',
        'branch': 'Sede Central',
        'photo_url': 'https://example.com/doc1.jpg',
      },
      {
        'id': 'doc_2',
        'name': 'Dra. Laura Paez',
        'specialty': 'Medicina General',
        'branch': 'Sede Norte',
        'photo_url': 'https://example.com/doc2.jpg',
      },
    ];

    final rawAppointments = [
      {
        'id': 'turno_101',
        'doctor': rawDoctors[0],
        'date_time': 'Viernes, 21 de Agosto - 10:30 hs',
        'office': 'Consultorio 304',
        'branch': 'Sede Central',
        'status': 'booked',
        'is_upcoming': true,
      },
      {
        'id': 'turno_100',
        'doctor': rawDoctors[1],
        'date_time': '10 Jul 2026',
        'office': 'Consultorio 102',
        'branch': 'Sede Norte',
        'status': 'attended',
        'is_upcoming': false,
      },
      {
        'id': 'turno_099',
        'doctor': rawDoctors[0],
        'date_time': '01 Jun 2026',
        'office': 'Consultorio 304',
        'branch': 'Sede Central',
        'status': 'cancelled_or_unknown',
      },
    ];

    setUp(() {
      mockService = MockAppointmentService();
      repository = AppointmentRepository(service: mockService);
    });

    group('getAvailableDoctors', () {
      test(
        'mapea la lista de médicos y guarda en caché en la primera llamada',
        () async {
          when(() => mockService.getAvailableDoctors())
              .thenAnswer((_) async => rawDoctors);

          final firstResult = await repository.getAvailableDoctors();
          final secondResult = await repository.getAvailableDoctors();

          expect(firstResult, hasLength(2));
          expect(firstResult[0].id, equals('doc_1'));
          expect(firstResult[0].name, equals('Dr. Roberto Gómez'));
          expect(firstResult[1].id, equals('doc_2'));
          expect(identical(firstResult, secondResult), isTrue);
          verify(() => mockService.getAvailableDoctors()).called(1);
        },
      );
    });

    group('getScheduledAppointments', () {
      test('mapea estados booked, attended y fallback a cancelled, además de is_upcoming nulo a false', () async {
        when(() => mockService.getScheduledAppointments())
            .thenAnswer((_) async => rawAppointments);

        final appointments = await repository.getScheduledAppointments();

        expect(appointments, hasLength(3));

        expect(appointments[0].id, equals('turno_101'));
        expect(appointments[0].status, equals(AppointmentStatus.booked));
        expect(appointments[0].isUpcoming, isTrue);
        expect(appointments[0].doctor.name, equals('Dr. Roberto Gómez'));

        expect(appointments[1].id, equals('turno_100'));
        expect(appointments[1].status, equals(AppointmentStatus.attended));
        expect(appointments[1].isUpcoming, isFalse);

        expect(appointments[2].id, equals('turno_099'));
        expect(appointments[2].status, equals(AppointmentStatus.cancelled));
        expect(appointments[2].isUpcoming, isFalse);

        final cached = await repository.getScheduledAppointments();
        expect(identical(appointments, cached), isTrue);
        verify(() => mockService.getScheduledAppointments()).called(1);
      });
    });

    group('bookAppointment', () {
      const selectedDoctor = Doctor(
        id: 'doc_2',
        name: 'Dra. Laura Paez',
        specialty: 'Medicina General',
        branch: 'Sede Norte',
        photoUrl: 'https://example.com/doc2.jpg',
      );

      test(
        'crea un nuevo turno cuando la caché previa está vacía y la inicializa',
        () async {
          when(
            () => mockService.createAppointment(
              appointmentData: any(named: 'appointmentData'),
            ),
          ).thenAnswer(
            (_) async => {
              'id': 'turno_999',
              'doctor': {
                'id': selectedDoctor.id,
                'name': selectedDoctor.name,
                'specialty': selectedDoctor.specialty,
                'branch': selectedDoctor.branch,
                'photo_url': selectedDoctor.photoUrl,
              },
              'date_time': '21 / 08 / 2026 - 15:00 HS',
              'office': 'Consultorio 304',
              'branch': 'Sede Norte',
              'status': 'booked',
              'is_upcoming': true,
            },
          );

          final created = await repository.bookAppointment(
            doctor: selectedDoctor,
            dateTime: '21 / 08 / 2026 - 15:00 HS',
          );

          expect(created.id, equals('turno_999'));
          expect(created.doctor.id, equals('doc_2'));
          expect(created.dateTime, equals('21 / 08 / 2026 - 15:00 HS'));
          expect(created.status, equals(AppointmentStatus.booked));
          expect(created.isUpcoming, isTrue);

          final scheduled = await repository.getScheduledAppointments();
          expect(scheduled, hasLength(1));
          expect(scheduled.first.id, equals('turno_999'));
          verifyNever(() => mockService.getScheduledAppointments());
        },
      );

      test('inserta el nuevo turno al inicio de la caché existente manteniendo las citas previas', () async {
        when(() => mockService.getScheduledAppointments())
            .thenAnswer((_) async => rawAppointments);
        when(
          () => mockService.createAppointment(
            appointmentData: any(named: 'appointmentData'),
          ),
        ).thenAnswer(
          (_) async => {
            'id': 'turno_nuevo',
            'doctor': {
              'id': selectedDoctor.id,
              'name': selectedDoctor.name,
              'specialty': selectedDoctor.specialty,
              'branch': selectedDoctor.branch,
              'photo_url': selectedDoctor.photoUrl,
            },
            'date_time': '21 / 08 / 2026 - 09:00 HS',
            'office': 'Consultorio 304',
            'branch': 'Sede Norte',
            'status': 'confirmed',
            'is_upcoming': true,
          },
        );

        await repository.getScheduledAppointments();

        await repository.bookAppointment(
          doctor: selectedDoctor,
          dateTime: '21 / 08 / 2026 - 09:00 HS',
        );

        final updatedList = await repository.getScheduledAppointments();
        expect(updatedList, hasLength(4));
        expect(updatedList.first.id, equals('turno_nuevo'));
        expect(updatedList.first.isUpcoming, isTrue);

        expect(updatedList[1].id, equals('turno_101'));
        expect(updatedList[1].isUpcoming, isTrue);
      });
    });

    group('getSpecialties', () {
      test(
        'obtiene especialidades desde el servicio y las almacena en cache',
        () async {
          when(() => mockService.getSpecialties()).thenAnswer(
            (_) async => ['Cardiología', 'Dermatología', 'Medicina General'],
          );

          final first = await repository.getSpecialties();
          final second = await repository.getSpecialties();

          expect(
            first,
            equals(['Cardiología', 'Dermatología', 'Medicina General']),
          );
          expect(identical(first, second), isTrue);
          verify(() => mockService.getSpecialties()).called(1);
        },
      );
    });

    group('getDoctorsBySpecialty', () {
      final sampleDoctors = [
        {
          'id': 'doc_1',
          'name': 'Dr. Roberto Gómez',
          'matricula': 'MN 145892',
          'specialty': 'Cardiología',
          'specialties': ['Cardiología'],
          'branch': 'Sede Central',
          'photo_url': 'https://example.com/doc1.jpg',
          'is_active': true,
        },
        {
          'id': 'doc_2',
          'name': 'Dra. Laura Páez',
          'matricula': 'MN 167431',
          'specialty': 'Medicina General',
          'specialties': ['Medicina General', 'Pediatría'],
          'branch': 'Sede Norte',
          'photo_url': 'https://example.com/doc2.jpg',
          'is_active': true,
        },
        {
          'id': 'doc_3',
          'name': 'Dr. Inactivo',
          'matricula': 'MN 999999',
          'specialty': 'Cardiología',
          'specialties': ['Cardiología'],
          'branch': 'Sede Sur',
          'photo_url': 'https://example.com/doc3.jpg',
          'is_active': false,
        },
      ];

      test('retorna todos los profesionales activos cuando specialty es nulo o "Todas"', () async {
        when(() => mockService.getAvailableDoctors())
            .thenAnswer((_) async => sampleDoctors);

        final resultNull = await repository.getDoctorsBySpecialty(null);
        expect(resultNull, hasLength(2));
        expect(resultNull.every((d) => d.isActive), isTrue);

        final resultAll = await repository.getDoctorsBySpecialty('Todas');
        expect(resultAll, hasLength(2));
      });

      test('filtra exclusivamente profesionales activos que posean la especialidad solicitada', () async {
        when(() => mockService.getAvailableDoctors())
            .thenAnswer((_) async => sampleDoctors);

        final cardiology = await repository.getDoctorsBySpecialty(
          'Cardiología',
        );
        expect(cardiology, hasLength(1));
        expect(cardiology[0].id, equals('doc_1'));

        final pediatrics = await repository.getDoctorsBySpecialty('Pediatría');
        expect(pediatrics, hasLength(1));
        expect(pediatrics[0].id, equals('doc_2'));

        final empty = await repository.getDoctorsBySpecialty('Traumatología');
        expect(empty, isEmpty);
      });
    });

    group('getDoctorSchedules', () {
      test('obtiene agendas médicas mapeadas a DoctorSchedule', () async {
        when(() => mockService.getDoctorSchedules()).thenAnswer(
          (_) async => [
            {
              'id': 'sch_1',
              'profesionalId': 'doc_1',
              'diaSemana': 1,
              'horaInicio': '08:00',
              'horaFin': '13:00',
              'duracionTurnoMinutos': 30,
              'consultorio': 'Consultorio 304',
              'activo': true,
            },
          ],
        );

        final schedules = await repository.getDoctorSchedules(
          doctorId: 'doc_1',
        );
        expect(schedules, hasLength(1));
        expect(schedules.first.id, equals('sch_1'));
        expect(schedules.first.doctorId, equals('doc_1'));
        expect(schedules.first.dayOfWeek, equals(1));
        expect(schedules.first.startTime, equals('08:00'));
        expect(schedules.first.endTime, equals('13:00'));
        expect(schedules.first.slotDurationMinutes, equals(30));
        expect(schedules.first.office, equals('Consultorio 304'));
      });
    });

    test('saveDoctorSchedule mapea la respuesta y actualiza la única caché de agendas', () async {
      when(() => mockService.getDoctorSchedules()).thenAnswer(
        (_) async => [
          {
            'id': 'sch_1',
            'profesionalId': 'doc_1',
            'diaSemana': 1,
            'horaInicio': '08:00',
            'horaFin': '13:00',
            'duracionTurnoMinutos': 30,
            'consultorio': 'Consultorio 304',
            'activo': true,
          },
        ],
      );
      when(
        () => mockService.saveDoctorSchedule(
          scheduleData: any(named: 'scheduleData'),
        ),
      ).thenAnswer(
        (_) async => {
          'id': 'sch_1',
          'profesionalId': 'doc_1',
          'diaSemana': 1,
          'horaInicio': '09:00',
          'horaFin': '14:00',
          'duracionTurnoMinutos': 30,
          'consultorio': 'Consultorio 305',
          'activo': true,
        },
      );

      await repository.getDoctorSchedules();
      final saved = await repository.saveDoctorSchedule(
        schedule: const DoctorSchedule(
          id: 'sch_1',
          doctorId: 'doc_1',
          dayOfWeek: 1,
          startTime: '09:00',
          endTime: '14:00',
          office: 'Consultorio 305',
        ),
      );

      expect(saved.startTime, '09:00');
      expect(saved.office, 'Consultorio 305');
      expect((await repository.getDoctorSchedules()).single, saved);
      verify(
        () => mockService.saveDoctorSchedule(
          scheduleData: any(named: 'scheduleData'),
        ),
      ).called(1);
    });

    group('getAvailableSlots', () {
      test('mapea fielmente la lista de slots y su disponibilidad tal como lo devuelve el servicio', () async {
        when(
          () => mockService.getAvailableTimeSlots(
            doctorId: 'doc_1',
            date: '21 de Agosto',
          ),
        ).thenAnswer(
          (_) async => [
            {
              'horaInicio': '09:00',
              'horaFin': '09:30',
              'consultorio': 'Consultorio 304',
              'disponible': true,
            },
            {
              'horaInicio': '10:30',
              'horaFin': '11:00',
              'consultorio': 'Consultorio 304',
              'disponible': false,
            },
          ],
        );

        final slots = await repository.getAvailableSlots(
          doctorId: 'doc_1',
          date: '21 de Agosto',
        );

        expect(slots, hasLength(2));
        expect(slots[0].startTime, equals('09:00'));
        expect(slots[0].isAvailable, isTrue);

        expect(slots[1].startTime, equals('10:30'));
        expect(slots[1].isAvailable, isFalse);
      });
    });

    group('cancelAppointment', () {
      test('invoca al servicio y actualiza el estado a cancelled e isUpcoming a false en caché', () async {
        when(() => mockService.getScheduledAppointments())
            .thenAnswer((_) async => rawAppointments);
        when(
          () => mockService.cancelAppointment(appointmentId: 'turno_101'),
        ).thenAnswer((_) async => {'id': 'turno_101', 'status': 'cancelled'});

        final cancelled = await repository.cancelAppointment('turno_101');

        expect(cancelled.id, equals('turno_101'));
        expect(cancelled.status, equals(AppointmentStatus.cancelled));
        expect(cancelled.isUpcoming, isFalse);

        final updatedList = await repository.getScheduledAppointments();
        final found = updatedList.firstWhere((a) => a.id == 'turno_101');
        expect(found.status, equals(AppointmentStatus.cancelled));
        expect(found.isUpcoming, isFalse);
      });
    });

    group('getUpcomingAppointments y getPastAppointments', () {
      test(
        'separa adecuadamente turnos activos futuros de los pasados/cancelados',
        () async {
          when(() => mockService.getScheduledAppointments())
              .thenAnswer((_) async => rawAppointments);

          final upcoming = await repository.getUpcomingAppointments();
          final past = await repository.getPastAppointments();

          expect(upcoming, hasLength(1));
          expect(upcoming.first.id, equals('turno_101'));

          expect(past, hasLength(2));
          expect(
            past.map((a) => a.id),
            containsAll(['turno_100', 'turno_099']),
          );
        },
      );
    });

    group('Spanish backend schema mapping', () {
      test('maps Profesional (_id, nombre, apellido, especialidades) and Cita (reservada, atendida, cancelada)', () async {
        when(() => mockService.getAvailableDoctors()).thenAnswer(
          (_) async => [
            {
              '_id': 'prof_1',
              'nombre': 'René',
              'apellido': 'Favaloro',
              'matricula': 'MN-45678',
              'especialidades': ['Cardiología', 'Cirugía Cardiovascular'],
              'activo': true,
            },
          ],
        );
        when(() => mockService.getScheduledAppointments()).thenAnswer(
          (_) async => [
            {
              '_id': 'cita_1',
              'pacienteId': 'pac_1',
              'profesionalId': {
                '_id': 'prof_1',
                'nombre': 'René',
                'apellido': 'Favaloro',
                'matricula': 'MN-45678',
                'especialidades': ['Cardiología'],
              },
              'especialidad': 'Cardiología',
              'consultorio': 'Consultorio 101',
              'fecha': '2026-11-09',
              'horaInicio': '08:00',
              'horaFin': '08:30',
              'estado': 'reservada',
            },
            {
              '_id': 'cita_2',
              'profesionalId': 'prof_1',
              'especialidad': 'Cardiología',
              'consultorio': 'Consultorio 101',
              'fecha': '2026-10-01',
              'horaInicio': '09:00',
              'estado': 'atendida',
            },
          ],
        );

        final doctors = await repository.getAvailableDoctors();
        expect(doctors.first.id, equals('prof_1'));
        expect(doctors.first.name, equals('René Favaloro'));
        expect(doctors.first.specialty, equals('Cardiología'));
        expect(doctors.first.medicalLicense, equals('MN-45678'));

        final appointments = await repository.getScheduledAppointments();
        expect(appointments, hasLength(2));
        expect(appointments[0].status, equals(AppointmentStatus.booked));
        expect(appointments[0].isUpcoming, isTrue);
        expect(appointments[0].doctor.name, equals('René Favaloro'));
        expect(appointments[0].dateTime, equals('09/11/2026 - 08:00 hs'));
        expect(appointments[0].office, equals('Consultorio 101'));

        expect(appointments[1].status, equals(AppointmentStatus.attended));
        expect(appointments[1].isUpcoming, isFalse);
      });

      test('defaults TimeSlot.isAvailable to true when backend omits disponible and passes slot horaFin/consultorio on booking', () async {
        const doctor = Doctor(
          id: 'prof_1',
          name: 'René Favaloro',
          specialty: 'Cardiología',
          branch: 'Sede Central',
          photoUrl: '',
        );

        when(
          () => mockService.getAvailableTimeSlots(
            doctorId: 'prof_1',
            date: '2026-11-09',
          ),
        ).thenAnswer(
          (_) async => [
            {
              'horaInicio': '08:00',
              'horaFin': '08:20',
              'consultorio': 'Consultorio 202',
            },
          ],
        );
        when(
          () => mockService.createAppointment(
            appointmentData: any(named: 'appointmentData'),
          ),
        ).thenAnswer(
          (_) async => {
            '_id': 'cita_99',
            'profesionalId': 'prof_1',
            'fecha': '2026-11-09',
            'horaInicio': '08:00',
            'horaFin': '08:20',
            'consultorio': 'Consultorio 202',
            'especialidad': 'Cardiología',
            'estado': 'reservada',
          },
        );

        final slots = await repository.getAvailableSlots(
          doctorId: 'prof_1',
          date: '2026-11-09',
        );
        expect(slots.single.isAvailable, isTrue);

        final created = await repository.bookAppointment(
          doctor: doctor,
          dateTime: '09 / 11 / 2026 - 08:00 HS',
        );

        expect(created.id, equals('cita_99'));
        expect(created.doctor.name, equals('René Favaloro'));
        final captured =
            verify(
                  () => mockService.createAppointment(
                    appointmentData: captureAny(named: 'appointmentData'),
                  ),
                ).captured.single
                as Map<String, dynamic>;
        expect(captured['profesionalId'], equals('prof_1'));
        expect(captured['practitionerId'], equals('prof_1'));
        expect(captured['fecha'], equals('2026-11-09'));
        expect(captured['date'], equals('2026-11-09'));
        expect(captured['horaInicio'], equals('08:00'));
        expect(captured['startTime'], equals('08:00'));
        expect(captured['horaFin'], equals('08:20'));
        expect(captured['endTime'], equals('08:20'));
        expect(captured['consultorio'], equals('Consultorio 202'));
        expect(captured['office'], equals('Consultorio 202'));
      });

      test('maps English backend practitioners, availability slots, and booked/attended statuses', () async {
        when(() => mockService.getAvailableDoctors()).thenAnswer(
          (_) async => [
            {
              '_id': 'prac_1',
              'firstName': 'René',
              'lastName': 'Favaloro',
              'licenseNumber': 'MN-9988',
              'specialties': ['Cardiología'],
              'isActive': true,
            },
          ],
        );
        when(
          () => mockService.getAvailableTimeSlots(
            doctorId: 'prac_1',
            date: '2026-11-15',
          ),
        ).thenAnswer(
          (_) async => [
            {
              'startTime': '10:00',
              'endTime': '10:30',
              'office': 'Consultorio 301',
              'available': true,
            },
          ],
        );
        when(() => mockService.getScheduledAppointments()).thenAnswer(
          (_) async => [
            {
              '_id': 'appt_1',
              'patientId': 'pat_1',
              'practitionerId': {
                '_id': 'prac_1',
                'firstName': 'René',
                'lastName': 'Favaloro',
                'licenseNumber': 'MN-9988',
                'specialties': ['Cardiología'],
              },
              'specialty': 'Cardiología',
              'office': 'Consultorio 301',
              'date': '2026-11-15',
              'startTime': '10:00',
              'endTime': '10:30',
              'status': 'booked',
            },
            {
              '_id': 'appt_2',
              'patientId': 'pat_1',
              'practitionerId': 'prac_1',
              'specialty': 'Cardiología',
              'office': 'Consultorio 301',
              'date': '2026-10-01',
              'startTime': '09:00',
              'status': 'attended',
            },
          ],
        );

        final doctors = await repository.getAvailableDoctors();
        expect(doctors.first.id, equals('prac_1'));
        expect(doctors.first.name, equals('René Favaloro'));
        expect(doctors.first.medicalLicense, equals('MN-9988'));
        expect(doctors.first.specialty, equals('Cardiología'));

        final slots = await repository.getAvailableSlots(
          doctorId: 'prac_1',
          date: '2026-11-15',
        );
        expect(slots.single.startTime, equals('10:00'));
        expect(slots.single.endTime, equals('10:30'));
        expect(slots.single.office, equals('Consultorio 301'));
        expect(slots.single.isAvailable, isTrue);

        final appointments = await repository.getScheduledAppointments();
        expect(appointments, hasLength(2));
        expect(appointments[0].status, equals(AppointmentStatus.booked));
        expect(appointments[0].isUpcoming, isTrue);
        expect(appointments[0].patientId, equals('pat_1'));
        expect(appointments[0].dateTime, equals('15/11/2026 - 10:00 hs'));
        expect(appointments[1].status, equals(AppointmentStatus.attended));
        expect(appointments[1].isUpcoming, isFalse);
      });
    });

    group('Almacenamiento Local Cifrado (AES-256) - T003', () {
      test(
        'persiste turnos en PatientEncryptedStorage al obtenerlos de la API',
        () async {
          final storage = InMemoryPatientEncryptedStorage();
          final repoWithStorage = AppointmentRepository(
            service: mockService,
            encryptedStorage: storage,
          );

          when(() => mockService.getScheduledAppointments())
              .thenAnswer((_) async => rawAppointments);

          final appointments = await repoWithStorage.getScheduledAppointments();
          expect(appointments, hasLength(3));

          final stored = await storage.loadAppointments();
          expect(stored, isNotNull);
          expect(stored, hasLength(3));
          expect(stored!.first.id, equals('turno_101'));
          expect(await repoWithStorage.getLastSyncTime(), isNotNull);
        },
      );

      test(
        'sirve turnos desde PatientEncryptedStorage cuando falla la red',
        () async {
          final storage = InMemoryPatientEncryptedStorage();
          final repoWithStorage = AppointmentRepository(
            service: mockService,
            encryptedStorage: storage,
          );

          // Pre-populate encrypted storage
          when(() => mockService.getScheduledAppointments())
              .thenAnswer((_) async => rawAppointments);
          await repoWithStorage.getScheduledAppointments();
          repoWithStorage.clearCache();

          // Simulate network failure
          when(() => mockService.getScheduledAppointments())
              .thenThrow(Exception('Sin conexión de red'));

          final offlineAppointments = await repoWithStorage
              .getScheduledAppointments(forceRefresh: true);
          expect(offlineAppointments, hasLength(3));
          expect(offlineAppointments.first.id, equals('turno_101'));
        },
      );

      test(
        'clearAllStorage purga la memoria y el almacenamiento cifrado local',
        () async {
          final storage = InMemoryPatientEncryptedStorage();
          final repoWithStorage = AppointmentRepository(
            service: mockService,
            encryptedStorage: storage,
          );

          when(() => mockService.getScheduledAppointments())
              .thenAnswer((_) async => rawAppointments);
          await repoWithStorage.getScheduledAppointments();

          expect(await storage.loadAppointments(), isNotNull);
          await repoWithStorage.clearAllStorage();

          expect(await storage.loadAppointments(), isNull);
        },
      );
    });

    group('D04: Reprogramación y CRUD de profesionales', () {
      test(
        'rescheduleAppointment llama PATCH /appointments/:id y actualiza caché',
        () async {
          when(() => mockService.getScheduledAppointments())
              .thenAnswer((_) async => rawAppointments);
          when(
            () => mockService.rescheduleOrUpdateAppointment(
              appointmentId: 'turno_101',
              updates: any(named: 'updates'),
            ),
          ).thenAnswer(
            (_) async => {
              '_id': 'turno_101',
              'doctor': rawDoctors[0],
              'date': '2026-12-10',
              'startTime': '15:00',
              'office': 'Consultorio 500',
              'status': 'booked',
            },
          );

          await repository.getScheduledAppointments();
          final updated = await repository.rescheduleAppointment(
            appointmentId: 'turno_101',
            date: '2026-12-10',
            startTime: '15:00',
            office: 'Consultorio 500',
          );

          expect(updated.id, equals('turno_101'));
          expect(updated.office, equals('Consultorio 500'));
          expect(updated.dateTime, equals('10/12/2026 - 15:00 hs'));
        },
      );

      test('createPractitioner, updatePractitioner, getPractitionerById y getPractitionerAvailability delegan al servicio', () async {
        when(
          () => mockService.createPractitioner(
            practitionerData: any(named: 'practitionerData'),
          ),
        ).thenAnswer(
          (_) async => {
            '_id': 'doc_new',
            'firstName': 'Lucía',
            'lastName': 'Paz',
            'licenseNumber': 'MN-321',
            'specialties': ['Dermatología'],
            'isActive': true,
          },
        );
        when(
          () => mockService.updatePractitioner(
            practitionerId: 'doc_new',
            practitionerData: any(named: 'practitionerData'),
          ),
        ).thenAnswer(
          (_) async => {
            '_id': 'doc_new',
            'firstName': 'Lucía',
            'lastName': 'Paz',
            'licenseNumber': 'MN-321',
            'specialties': ['Dermatología'],
            'isActive': false,
          },
        );
        when(() => mockService.getPractitionerById(practitionerId: 'doc_new'))
            .thenAnswer(
              (_) async => {
                '_id': 'doc_new',
                'firstName': 'Lucía',
                'lastName': 'Paz',
                'licenseNumber': 'MN-321',
                'specialties': ['Dermatología'],
                'isActive': false,
              },
            );
        when(
          () => mockService.getPractitionerAvailability(
            practitionerId: 'doc_new',
          ),
        ).thenAnswer(
          (_) async => [
            {
              '_id': 'sch_new',
              'practitionerId': 'doc_new',
              'dayOfWeek': 3,
              'startTime': '09:00',
              'endTime': '12:00',
              'slotDurationMinutes': 30,
              'office': 'Consultorio 1',
              'isActive': true,
            },
          ],
        );

        final created = await repository.createPractitioner(
          email: 'lucia@vitalis.com',
          password: 'Password123!',
          licenseNumber: 'MN-321',
          firstName: 'Lucía',
          lastName: 'Paz',
          specialties: ['Dermatología'],
        );
        expect(created.id, equals('doc_new'));
        expect(created.name, equals('Lucía Paz'));

        final updated = await repository.updatePractitioner(
          practitionerId: 'doc_new',
          isActive: false,
        );
        expect(updated.isActive, isFalse);

        final fetched = await repository.getPractitionerById('doc_new');
        expect(fetched.medicalLicense, equals('MN-321'));

        final availability = await repository.getPractitionerAvailability(
          'doc_new',
        );
        expect(availability, hasLength(1));
        expect(availability.first.dayOfWeek, equals(3));
      });

      test('createPractitioner y getAvailableDoctors mapean correctamente respuestas con {practitioner, user} y userId populado', () async {
        when(
          () => mockService.createPractitioner(
            practitionerData: any(named: 'practitionerData'),
          ),
        ).thenAnswer(
          (_) async => {
            'practitioner': {
              '_id': 'doc_nested',
              'licenseNumber': '458954',
              'specialties': ['Cardiología'],
              'isActive': true,
            },
            'user': {
              '_id': 'usr_nested',
              'firstName': 'Nico',
              'lastName': 'Porr',
            },
          },
        );

        when(() => mockService.getAvailableDoctors()).thenAnswer(
          (_) async => [
            {
              '_id': 'doc_nested',
              'userId': {'firstName': 'Nico', 'lastName': 'Porr'},
              'licenseNumber': '458954',
              'specialties': ['Cardiología'],
              'isActive': true,
            },
          ],
        );

        final created = await repository.createPractitioner(
          email: 'nico@vitalis.com',
          password: 'Password123!',
          licenseNumber: '458954',
          firstName: 'Nico',
          lastName: 'Porr',
          specialties: ['Cardiología'],
        );

        expect(created.id, equals('doc_nested'));
        expect(created.name, equals('Nico Porr'));
        expect(created.specialty, equals('Cardiología'));
        expect(created.allSpecialties, equals(['Cardiología']));
        expect(created.medicalLicense, equals('458954'));

        final fetched = await repository.getAvailableDoctors(
          forceRefresh: true,
        );
        expect(fetched, hasLength(1));
        expect(fetched.first.name, equals('Nico Porr'));
        expect(fetched.first.specialty, equals('Cardiología'));
      });
    });

    group('watchScheduledAppointments', () {
      test('emits updated appointments when dateTime, office, or doctor changes despite same id and status', () async {
        var pollCount = 0;
        when(() => mockService.getScheduledAppointments())
            .thenAnswer((_) async {
              pollCount++;
              if (pollCount == 1) {
                return [
                  {
                    '_id': 'cita_1',
                    'profesionalId': rawDoctors[0],
                    'especialidad': 'Cardiología',
                    'consultorio': 'Consultorio 304',
                    'fecha': '2026-11-10',
                    'horaInicio': '09:00',
                    'estado': 'reservada',
                  },
                ];
              }
              if (pollCount == 2) {
                // Exact same snapshot -> distinct() should suppress emission.
                return [
                  {
                    '_id': 'cita_1',
                    'profesionalId': rawDoctors[0],
                    'especialidad': 'Cardiología',
                    'consultorio': 'Consultorio 304',
                    'fecha': '2026-11-10',
                    'horaInicio': '09:00',
                    'estado': 'reservada',
                  },
                ];
              }
              // Rescheduled date/time and office with identical id and status.
              return [
                {
                  '_id': 'cita_1',
                  'profesionalId': rawDoctors[0],
                  'especialidad': 'Cardiología',
                  'consultorio': 'Consultorio 501',
                  'fecha': '2026-11-12',
                  'horaInicio': '14:30',
                  'estado': 'reservada',
                },
              ];
            });

        final emissions = await repository
            .watchScheduledAppointments(
              pollInterval: const Duration(milliseconds: 10),
            )
            .take(2)
            .toList();

        expect(emissions, hasLength(2));
        expect(emissions[0].single.office, equals('Consultorio 304'));
        expect(emissions[1].single.office, equals('Consultorio 501'));
        expect(emissions[1].single.dateTime, equals('12/11/2026 - 14:30 hs'));
      });
    });
  });
}
