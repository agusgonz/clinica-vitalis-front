import 'package:clinica_vitalis_app/core/services/clinical_event_bus.dart';
import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/patient.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/health_staff_home_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  late MockAppointmentRepository appointmentRepository;
  late MockPatientRepository patientRepository;
  late HealthStaffHomeViewModel viewModel;

  setUp(() {
    appointmentRepository = MockAppointmentRepository();
    patientRepository = MockPatientRepository();
    when(() => appointmentRepository.getScheduledAppointments())
        .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
    when(() => patientRepository.getPatients(forceRefresh: false))
        .thenAnswer((_) async => [TestFixtures.patient]);
    viewModel = HealthStaffHomeViewModel(
      appointmentRepository: appointmentRepository,
      patientRepository: patientRepository,
    );
  });

  test('carga los turnos asignados y sus pacientes', () async {
    await viewModel.load(doctorId: 'doc_1');

    expect(viewModel.status, LoadingStatus.success);
    expect(viewModel.appointments, [TestFixtures.upcomingAppointment]);
    expect(viewModel.patientsWithAppointments, [TestFixtures.patient]);
    expect(
      viewModel.patientFor(TestFixtures.upcomingAppointment),
      TestFixtures.patient,
    );
    expect(viewModel.citedCount, 1);
  });

  test('filtra por estado y permite avanzar el estado de atención', () async {
    await viewModel.load(doctorId: 'doc_1');
    viewModel.setDateFilter(null);

    viewModel.updateAppointmentStatus(
      TestFixtures.upcomingAppointment,
      HealthAppointmentStatus.cancelled,
    );

    expect(viewModel.citedCount, 0);
    expect(viewModel.filteredAppointments, hasLength(1));

    viewModel.filterByStatus(HealthAppointmentStatus.attended);
    expect(viewModel.filteredAppointments, isEmpty);

    viewModel.updateAppointmentStatus(
      TestFixtures.upcomingAppointment,
      HealthAppointmentStatus.attended,
    );
    expect(viewModel.attendedCount, 1);
    expect(viewModel.citedCount, 0);
    expect(viewModel.filteredAppointments, hasLength(1));
  });

  test('omite turnos asignados a otros profesionales', () async {
    when(() => appointmentRepository.getScheduledAppointments()).thenAnswer(
      (_) async => [
        TestFixtures.upcomingAppointment,
        TestFixtures.finishedAppointment,
      ],
    );

    await viewModel.load(doctorId: 'doc_1');

    expect(viewModel.appointments, [TestFixtures.upcomingAppointment]);
  });

  test('expone error recuperable cuando falla la carga', () async {
    when(() => appointmentRepository.getScheduledAppointments())
        .thenThrow(Exception('offline'));

    await viewModel.load(doctorId: 'doc_1');

    expect(viewModel.status, LoadingStatus.error);
    expect(viewModel.errorMessage, isNotNull);
  });

  test(
    'tolera 403 en lectura de turnos para profesional y carga pacientes',
    () async {
      when(() => appointmentRepository.getScheduledAppointments())
          .thenThrow(const ForbiddenException());

      await viewModel.load(doctorId: 'doc_1');

      expect(viewModel.status, LoadingStatus.success);
      expect(viewModel.appointmentsAccessRestricted, isTrue);
      expect(viewModel.appointments, isEmpty);
      expect(viewModel.patients, [TestFixtures.patient]);
      expect(viewModel.errorMessage, isNull);
    },
  );

  test('filterByAppointmentStatus mantiene estados locales waiting/inConsultation dentro de booked', () async {
    await viewModel.load(doctorId: 'doc_1');
    viewModel.setDateFilter(null);

    viewModel.updateAppointmentStatus(
      TestFixtures.upcomingAppointment,
      HealthAppointmentStatus.waiting,
    );
    viewModel.filterByAppointmentStatus(AppointmentStatus.booked);

    expect(viewModel.filteredAppointments, hasLength(1));
    expect(
      viewModel.backendStatusFor(TestFixtures.upcomingAppointment),
      equals(AppointmentStatus.booked),
    );

    viewModel.filterByAppointmentStatus(AppointmentStatus.attended);
    expect(viewModel.filteredAppointments, isEmpty);
  });

  test(
    'expone grilla horaria, calendario semanal y filtros por fecha/paciente',
    () async {
      final mondayAppointment = Appointment(
        id: 'turno_mon',
        doctor: TestFixtures.doctor1,
        patientId: TestFixtures.patient.id,
        reason: 'Control cardiológico',
        dateTime: '09/11/2026 - 08:30 hs',
        office: 'Consultorio 101',
        branch: 'Sede Central',
        status: AppointmentStatus.booked,
      );
      const wednesdayAppointment = Appointment(
        id: 'turno_wed',
        doctor: TestFixtures.doctor1,
        patientId: 'pac_999',
        reason: 'Electrocardiograma',
        dateTime: '11/11/2026 - 10:00 hs',
        office: 'Consultorio 202',
        branch: 'Sede Central',
        status: AppointmentStatus.attended,
      );
      when(() => appointmentRepository.getScheduledAppointments()).thenAnswer(
        (_) async => [wednesdayAppointment, mondayAppointment],
      );

      final calendarViewModel = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
        clock: Clock.fixed(DateTime(2026, 11, 10, 9, 0)),
      );
      addTearDown(calendarViewModel.dispose);

      await calendarViewModel.load(doctorId: 'doc_1');

      expect(
        calendarViewModel.viewMode,
        equals(HealthStaffAgendaViewMode.dailyWorklist),
      );
      expect(calendarViewModel.isTodaySelected, isTrue);
      expect(calendarViewModel.filteredAppointments, isEmpty);

      calendarViewModel.setDateFilter(null);
      calendarViewModel.setViewMode(HealthStaffAgendaViewMode.hourlyGrid);
      expect(
        calendarViewModel.gridOfficeColumns,
        equals(['Consultorio 101', 'Consultorio 202']),
      );
      expect(calendarViewModel.gridTimeRows, equals(['08:30', '10:00']));
      expect(
        calendarViewModel.appointmentsForCell('08:30', 'Consultorio 101'),
        equals([mondayAppointment]),
      );

      calendarViewModel.setViewMode(HealthStaffAgendaViewMode.weeklyCalendar);
      expect(
        calendarViewModel.weekDays.first,
        equals(DateTime(2026, 11, 9)),
      );
      expect(
        calendarViewModel.appointmentsForDay(DateTime(2026, 11, 9)),
        equals([mondayAppointment]),
      );
      expect(
        calendarViewModel.appointmentsForDay(DateTime(2026, 11, 11)),
        equals([wednesdayAppointment]),
      );

      calendarViewModel.shiftWeek(1);
      expect(
        calendarViewModel.weekDays.first,
        equals(DateTime(2026, 11, 16)),
      );

      calendarViewModel.setDateFilter(DateTime(2026, 11, 11));
      expect(calendarViewModel.filteredAppointments, equals([wednesdayAppointment]));
      expect(
        calendarViewModel.weekDays.first,
        equals(DateTime(2026, 11, 9)),
      );

      calendarViewModel.clearFilters();
      calendarViewModel.setPatientQuery('38.492');
      expect(calendarViewModel.filteredAppointments, equals([mondayAppointment]));
      expect(calendarViewModel.hasActiveFilters, isTrue);

      calendarViewModel.clearFilters();
      expect(calendarViewModel.hasActiveFilters, isFalse);
      expect(calendarViewModel.filteredAppointments, hasLength(2));
    },
  );

  test(
    'cancelAppointment cancela el turno, actualiza estado y emite evento sin auto-recarga',
    () async {
      final eventBus = ClinicalEventBus();
      addTearDown(eventBus.dispose);
      final emitted = <ClinicalEvent>[];
      final sub = eventBus.on<ClinicalEvent>().listen(emitted.add);
      addTearDown(sub.cancel);

      final cancelledAppointment = Appointment(
        id: TestFixtures.upcomingAppointment.id,
        doctor: TestFixtures.upcomingAppointment.doctor,
        patientId: TestFixtures.upcomingAppointment.patientId,
        reason: TestFixtures.upcomingAppointment.reason,
        dateTime: TestFixtures.upcomingAppointment.dateTime,
        office: TestFixtures.upcomingAppointment.office,
        branch: TestFixtures.upcomingAppointment.branch,
        status: AppointmentStatus.cancelled,
        isUpcoming: false,
      );
      when(() => appointmentRepository.cancelAppointment('turno_101'))
          .thenAnswer((_) async => cancelledAppointment);

      final vm = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
        eventBus: eventBus,
      );
      addTearDown(vm.dispose);

      await vm.load(doctorId: 'doc_1');
      final ok = await vm.cancelAppointment('turno_101');
      await Future<void>.delayed(Duration.zero);

      expect(ok, isTrue);
      expect(vm.mutationStatus, equals(LoadingStatus.success));
      expect(
        vm.statusFor(vm.appointments.single),
        equals(HealthAppointmentStatus.cancelled),
      );
      expect(emitted, [const AppointmentCancelled('turno_101')]);
      verify(() => appointmentRepository.getScheduledAppointments()).called(1);
    },
  );

  test(
    'cancelAppointment expone mensaje de ApiException si falla en el backend',
    () async {
      when(() => appointmentRepository.cancelAppointment('turno_101')).thenThrow(
        const ForbiddenException(
          message: 'No podés cancelar turnos de otro médico',
        ),
      );

      await viewModel.load(doctorId: 'doc_1');
      final ok = await viewModel.cancelAppointment('turno_101');

      expect(ok, isFalse);
      expect(viewModel.mutationStatus, equals(LoadingStatus.error));
      expect(
        viewModel.mutationErrorMessage,
        equals('No podés cancelar turnos de otro médico'),
      );
    },
  );

  test(
    'inicia en Hoy, calcula contadores diarios, prioriza siguiente paciente y navega entre días',
    () async {
      final todayBooked = Appointment(
        id: 'turno_today_1',
        doctor: TestFixtures.doctor1,
        patientId: TestFixtures.patient.id,
        reason: 'Control HTA',
        dateTime: '10/11/2026 - 09:00 hs',
        office: 'Consultorio 101',
        branch: 'Sede Central',
        status: AppointmentStatus.booked,
      );
      final todayWaiting = Appointment(
        id: 'turno_today_2',
        doctor: TestFixtures.doctor1,
        patientId: TestFixtures.patient.id,
        reason: 'Electrocardiograma',
        dateTime: '10/11/2026 - 10:00 hs',
        office: 'Consultorio 101',
        branch: 'Sede Central',
        status: AppointmentStatus.booked,
      );
      final todayAttended = Appointment(
        id: 'turno_today_3',
        doctor: TestFixtures.doctor1,
        patientId: TestFixtures.patient.id,
        reason: 'Control previo',
        dateTime: '10/11/2026 - 08:00 hs',
        office: 'Consultorio 101',
        branch: 'Sede Central',
        status: AppointmentStatus.attended,
      );
      final tomorrowBooked = Appointment(
        id: 'turno_tomorrow',
        doctor: TestFixtures.doctor1,
        patientId: TestFixtures.patient.id,
        reason: 'Seguimiento',
        dateTime: '11/11/2026 - 09:30 hs',
        office: 'Consultorio 101',
        branch: 'Sede Central',
        status: AppointmentStatus.booked,
      );
      when(() => appointmentRepository.getScheduledAppointments()).thenAnswer(
        (_) async => [
          todayBooked,
          todayWaiting,
          todayAttended,
          tomorrowBooked,
        ],
      );

      final dailyVm = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepository,
        patientRepository: patientRepository,
        clock: Clock.fixed(DateTime(2026, 11, 10, 8, 30)),
      );
      addTearDown(dailyVm.dispose);

      await dailyVm.load(doctorId: 'doc_1');

      expect(dailyVm.isTodaySelected, isTrue);
      expect(dailyVm.scopedTotalCount, equals(3));
      expect(dailyVm.scopedPendingCount, equals(2));
      expect(dailyVm.scopedAttendedCount, equals(1));

      // Waiting takes priority over cited for nextBookedAppointment
      dailyVm.updateAppointmentStatus(
        todayWaiting,
        HealthAppointmentStatus.waiting,
      );
      expect(dailyVm.nextBookedAppointment?.id, equals('turno_today_2'));

      dailyVm.shiftSelectedDate(1);
      expect(dailyVm.isTodaySelected, isFalse);
      expect(dailyVm.scopedTotalCount, equals(1));
      expect(dailyVm.filteredAppointments, equals([tomorrowBooked]));

      dailyVm.selectToday();
      expect(dailyVm.isTodaySelected, isTrue);
      expect(dailyVm.scopedTotalCount, equals(3));
    },
  );

  test(
    'cancelAppointment reenvía cancellationReason al repositorio cuando se informa',
    () async {
      final cancelledCopy = Appointment(
        id: TestFixtures.upcomingAppointment.id,
        doctor: TestFixtures.upcomingAppointment.doctor,
        patientId: TestFixtures.upcomingAppointment.patientId,
        reason: TestFixtures.upcomingAppointment.reason,
        dateTime: TestFixtures.upcomingAppointment.dateTime,
        office: TestFixtures.upcomingAppointment.office,
        branch: TestFixtures.upcomingAppointment.branch,
        status: AppointmentStatus.cancelled,
        isUpcoming: false,
      );
      when(
        () => appointmentRepository.cancelAppointment(
          'turno_101',
          cancellationReason: 'Ausencia del profesional',
        ),
      ).thenAnswer((_) async => cancelledCopy);

      await viewModel.load(doctorId: 'doc_1');
      final ok = await viewModel.cancelAppointment(
        'turno_101',
        cancellationReason: 'Ausencia del profesional',
      );

      expect(ok, isTrue);
      verify(
        () => appointmentRepository.cancelAppointment(
          'turno_101',
          cancellationReason: 'Ausencia del profesional',
        ),
      ).called(1);
    },
  );

  test(
    'permite alternar scope a Todo el padrón y buscar pacientes en servidor',
    () async {
      const walkInPatient = Patient(
        id: 'pac_walkin',
        name: 'Carlos Santoro',
        dni: '12345678',
        birthDate: '20/04/1985',
        sex: 'Masculino',
        phone: '2614445566',
        email: 'carlos@vitalis.com',
        address: 'Av. San Martín 1234',
        plan: 'OSDE',
        photoUrl: '',
        metrics: [],
      );
      when(() => patientRepository.searchPatients('Santoro'))
          .thenAnswer((_) async => [walkInPatient]);

      await viewModel.load(doctorId: 'doc_1');
      expect(
        viewModel.patientsScope,
        equals(HealthStaffPatientsScope.withAppointments),
      );

      viewModel.setPatientsScope(HealthStaffPatientsScope.allDirectory);
      await viewModel.searchDirectoryPatients('Santoro');

      expect(
        viewModel.patientsScope,
        equals(HealthStaffPatientsScope.allDirectory),
      );
      expect(viewModel.directoryPatients, equals([walkInPatient]));
      expect(viewModel.isSearchingDirectory, isFalse);

      await viewModel.searchDirectoryPatients('');
      expect(viewModel.directoryPatients, equals([TestFixtures.patient]));
    },
  );
}
