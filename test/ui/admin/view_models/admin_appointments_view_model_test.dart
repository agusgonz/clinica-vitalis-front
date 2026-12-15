import 'dart:async';

import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/ui/admin/view_models/admin_appointments_view_model.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('AdminAppointmentsViewModel', () {
    late MockAppointmentRepository mockAppointmentRepo;
    late MockPatientRepository mockPatientRepo;
    late AdminAppointmentsViewModel viewModel;

    final fixedNow = DateTime(2026, 8, 21, 10, 0);
    const appt1 = Appointment(
      id: 'app_1',
      doctor: TestFixtures.doctor1,
      patientId: 'pac_123',
      dateTime: '21 / 08 / 2026 - 09:00 HS',
      office: 'Consultorio 1',
      branch: 'Sede Central',
      reason: 'Control Cardiológico',
      status: AppointmentStatus.booked,
      isUpcoming: true,
    );
    const appt2 = Appointment(
      id: 'app_2',
      doctor: TestFixtures.doctor2,
      patientId: 'pac_999',
      dateTime: '22 / 08 / 2026 - 15:00 HS',
      office: 'Consultorio 4',
      branch: 'Sede Norte',
      reason: 'Consulta Dermatológica',
      status: AppointmentStatus.attended,
      isUpcoming: false,
    );
    const appt3 = Appointment(
      id: 'app_3',
      doctor: TestFixtures.doctor1,
      patientId: 'pac_123',
      dateTime: '21 / 08 / 2026 - 11:00 HS',
      office: 'Consultorio 1',
      branch: 'Sede Central',
      reason: 'Electrocardiograma',
      status: AppointmentStatus.cancelled,
      isUpcoming: false,
    );

    setUp(() {
      mockAppointmentRepo = MockAppointmentRepository();
      mockPatientRepo = MockPatientRepository();
      when(
        () => mockAppointmentRepo.getScheduledAppointments(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [appt1, appt2, appt3]);
      when(
        () => mockAppointmentRepo.getAvailableDoctors(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(
        () => mockPatientRepo.getPatients(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.patient]);

      viewModel = AdminAppointmentsViewModel(
        appointmentRepository: mockAppointmentRepo,
        patientRepository: mockPatientRepo,
        clock: Clock.fixed(fixedNow),
      );
    });

    tearDown(() => viewModel.dispose());

    test('load() obtiene turnos, profesionales y pacientes', () async {
      await viewModel.load();

      expect(viewModel.status, LoadingStatus.success);
      expect(viewModel.appointments, hasLength(3));
      expect(viewModel.doctors, hasLength(2));
      expect(viewModel.patients, hasLength(1));
      expect(viewModel.gridColumns, hasLength(2));
      expect(viewModel.gridTimeRows, equals(['09:00', '11:00', '15:00']));
    });

    test('filtra por fecha, profesional, paciente y estado (booked/attended/cancelled)', () async {
      await viewModel.load();

      viewModel.selectDoctorFilter('doc_1');
      expect(
        viewModel.filteredAppointments.map((a) => a.id),
        equals(['app_1', 'app_3']),
      );

      viewModel.selectStatusFilter(AppointmentStatus.cancelled);
      expect(
        viewModel.filteredAppointments.map((a) => a.id),
        equals(['app_3']),
      );

      viewModel.clearFilters();
      viewModel.setPatientQuery('María');
      expect(
        viewModel.filteredAppointments.map((a) => a.id),
        equals(['app_1', 'app_3']),
      );

      viewModel.clearFilters();
      viewModel.setDateFilter(DateTime(2026, 8, 22));
      expect(
        viewModel.filteredAppointments.map((a) => a.id),
        equals(['app_2']),
      );
    });

    test('conmuta entre grilla horaria y calendario semanal con navegación de semana', () async {
      await viewModel.load();

      expect(viewModel.viewMode, AdminAppointmentsViewMode.hourlyGrid);
      viewModel.setViewMode(AdminAppointmentsViewMode.weeklyCalendar);
      expect(viewModel.viewMode, AdminAppointmentsViewMode.weeklyCalendar);
      expect(viewModel.weekDays, hasLength(7));
      expect(viewModel.appointmentsForDay(DateTime(2026, 8, 21)), [
        appt1,
        appt3,
      ]);
      expect(viewModel.appointmentsForDay(DateTime(2026, 8, 22)), [appt2]);

      final initialMonday = viewModel.weekStart;
      viewModel.shiftWeek(1);
      expect(
        viewModel.weekStart,
        equals(initialMonday.add(const Duration(days: 7))),
      );
    });

    test(
      'actualiza turnos en tiempo real mediante watchScheduledAppointments',
      () async {
        final controller = StreamController<List<Appointment>>.broadcast();
        addTearDown(controller.close);
        when(() => mockAppointmentRepo.watchScheduledAppointments())
            .thenAnswer((_) => controller.stream);

        await viewModel.load();
        viewModel.startRealtimeMonitoring();

        controller.add([appt2]);
        await Future<void>.delayed(Duration.zero);

        expect(viewModel.appointments, equals([appt2]));
      },
    );

    test(
      'D06: rescheduleAppointment actualiza turno y expone conflicto 409',
      () async {
        await viewModel.load();

        final rescheduled = appt1.copyWith(
          dateTime: '23 / 08 / 2026 - 10:30 HS',
          office: 'Consultorio 3',
        );
        when(
          () => mockAppointmentRepo.rescheduleAppointment(
            appointmentId: 'app_1',
            date: '2026-08-23',
            startTime: '10:30',
            endTime: null,
            practitionerId: 'doc_1',
            office: 'Consultorio 3',
            specialty: 'Cardiología',
          ),
        ).thenAnswer((_) async => rescheduled);

        final ok = await viewModel.rescheduleAppointment(
          appointmentId: 'app_1',
          date: '2026-08-23',
          startTime: '10:30',
          practitionerId: 'doc_1',
          office: 'Consultorio 3',
          specialty: 'Cardiología',
        );

        expect(ok, isTrue);
        expect(viewModel.mutationStatus, LoadingStatus.success);
        expect(
          viewModel.appointments.firstWhere((a) => a.id == 'app_1').office,
          equals('Consultorio 3'),
        );

        when(
          () => mockAppointmentRepo.rescheduleAppointment(
            appointmentId: 'app_1',
            date: '2026-08-23',
            startTime: '11:00',
            endTime: null,
            practitionerId: 'doc_1',
            office: 'Consultorio 3',
            specialty: 'Cardiología',
          ),
        ).thenThrow(const ConflictException());

        final failed = await viewModel.rescheduleAppointment(
          appointmentId: 'app_1',
          date: '2026-08-23',
          startTime: '11:00',
          practitionerId: 'doc_1',
          office: 'Consultorio 3',
          specialty: 'Cardiología',
        );

        expect(failed, isFalse);
        expect(viewModel.mutationStatus, LoadingStatus.error);
        expect(viewModel.mutationErrorMessage, contains('409'));
      },
    );

    test('D06: cancelAppointment y createCounterAppointment actualizan el estado del monitor', () async {
      await viewModel.load();

      final cancelledAppt = appt1.copyWith(
        status: AppointmentStatus.cancelled,
        isUpcoming: false,
      );
      when(() => mockAppointmentRepo.cancelAppointment('app_1'))
          .thenAnswer((_) async => cancelledAppt);

      final cancelOk = await viewModel.cancelAppointment('app_1');
      expect(cancelOk, isTrue);
      expect(
        viewModel.appointments.firstWhere((a) => a.id == 'app_1').status,
        AppointmentStatus.cancelled,
      );

      const created = Appointment(
        id: 'app_new',
        doctor: TestFixtures.doctor1,
        patientId: 'pac_123',
        dateTime: '24 / 08 / 2026 - 10:00 HS',
        office: 'Consultorio 1',
        branch: 'Sede Central',
        status: AppointmentStatus.booked,
        isUpcoming: true,
      );
      when(
        () => mockAppointmentRepo.bookAppointment(
          doctor: TestFixtures.doctor1,
          dateTime: '24 / 08 / 2026 - 10:00 HS',
          patientId: 'pac_123',
          reason: 'Control',
        ),
      ).thenAnswer((_) async => created);

      final bookOk = await viewModel.createCounterAppointment(
        doctor: TestFixtures.doctor1,
        dateTime: '24 / 08 / 2026 - 10:00 HS',
        patientId: 'pac_123',
        reason: 'Control',
      );
      expect(bookOk, isTrue);
      expect(viewModel.appointments.first.id, equals('app_new'));
    });
  });
}
