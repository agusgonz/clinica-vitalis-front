import 'dart:async';

import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/time_slot.dart';
import 'package:clinica_vitalis_app/ui/appointments/view_models/appointment_view_model.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

class FakeAppointment extends Fake implements Appointment {}

void main() {
  setUpAll(() {
    registerFallbackValue(FakeDoctor());
    registerFallbackValue(FakeAppointment());
  });

  group('AppointmentViewModel', () {
    late MockAppointmentRepository mockRepository;
    late MockNotificationRepository mockNotificationRepository;
    late AppointmentViewModel viewModel;

    setUp(() {
      mockRepository = MockAppointmentRepository();
      mockNotificationRepository = MockNotificationRepository();

      when(() => mockNotificationRepository.requestNotificationPermission())
          .thenAnswer((_) async => true);
      when(
        () => mockNotificationRepository.scheduleAppointmentReminder(
          appointmentId: any(named: 'appointmentId'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async => true);
      when(
        () => mockNotificationRepository.scheduleReminderForAppointment(
          any(),
          title: any(named: 'title'),
          body: any(named: 'body'),
        ),
      ).thenAnswer((_) async => true);
      when(() => mockNotificationRepository.cancelAppointmentReminder(any()))
          .thenAnswer((_) async {});

      viewModel = AppointmentViewModel(
        repository: mockRepository,
        notificationRepository: mockNotificationRepository,
        initialDate: DateTime(2026, 8, 21),
      );
    });

    test('tiene los valores por defecto esperados al inicializarse', () {
      expect(viewModel.status, equals(LoadingStatus.loading));
      expect(viewModel.doctors, isEmpty);
      expect(viewModel.selectedSpecialty, isNull);
      expect(viewModel.selectedDoctor, isNull);
      expect(viewModel.selectedTime, equals('09:00 HS'));
    });

    test('load() obtiene médicos disponibles, selecciona el primer médico por defecto y pasa a success', () async {
      when(
        () => mockRepository.getAvailableDoctors(),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(() => mockRepository.getSpecialties())
          .thenAnswer((_) async => ['Cardiología', 'Dermatología']);
      when(
        () => mockRepository.getAvailableSlots(
          doctorId: any(named: 'doctorId'),
          date: any(named: 'date'),
        ),
      ).thenAnswer(
        (_) async => [
          const TimeSlot(
            startTime: '09:00',
            endTime: '09:30',
            isAvailable: true,
          ),
        ],
      );

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.doctors, hasLength(2));
      expect(viewModel.selectedDoctor, equals(TestFixtures.doctor1));
    });

    test(
      'load() deja selectedDoctor en null si la lista de médicos está vacía',
      () async {
        when(() => mockRepository.getAvailableDoctors())
            .thenAnswer((_) async => []);
        when(() => mockRepository.getSpecialties()).thenAnswer((_) async => []);

        await viewModel.load();

        expect(viewModel.status, equals(LoadingStatus.success));
        expect(viewModel.selectedDoctor, isNull);
      },
    );

    test(
      'load() asigna LoadingStatus.error cuando ocurre una excepción',
      () async {
        when(() => mockRepository.getAvailableDoctors())
            .thenThrow(Exception('Error al cargar médicos'));

        await viewModel.load();

        expect(viewModel.status, equals(LoadingStatus.error));
      },
    );

    test('confirmAppointment() agenda el turno en el repositorio, programa recordatorio y retorna true', () async {
      viewModel.selectDoctor(TestFixtures.doctor1);
      viewModel.selectTime('10:30 HS');

      when(
        () => mockRepository.bookAppointment(
          doctor: TestFixtures.doctor1,
          dateTime: '21 / 08 / 2026 - 10:30 HS',
          patientId: any(named: 'patientId'),
          reason: any(named: 'reason'),
        ),
      ).thenAnswer((_) async => TestFixtures.upcomingAppointment);

      final result = await viewModel.confirmAppointment();

      expect(result, isTrue);
      verify(
        () => mockRepository.bookAppointment(
          doctor: TestFixtures.doctor1,
          dateTime: '21 / 08 / 2026 - 10:30 HS',
          patientId: any(named: 'patientId'),
          reason: any(named: 'reason'),
        ),
      ).called(1);
      verify(
        () => mockNotificationRepository.scheduleReminderForAppointment(
          TestFixtures.upcomingAppointment,
          title: any(named: 'title'),
          body: any(named: 'body'),
        ),
      ).called(1);
    });

    test('confirmAppointment delega el recordatorio únicamente en NotificationRepository sin acoplar LocalNotificationService', () async {
      final reminderViewModel = AppointmentViewModel(
        repository: mockRepository,
        notificationRepository: mockNotificationRepository,
        initialDate: DateTime.now().add(const Duration(days: 5)),
      );
      reminderViewModel.selectDoctor(TestFixtures.doctor1);
      reminderViewModel.selectTime('10:30 HS');
      when(
        () => mockRepository.bookAppointment(
          doctor: TestFixtures.doctor1,
          dateTime: any(named: 'dateTime'),
          patientId: any(named: 'patientId'),
          reason: any(named: 'reason'),
        ),
      ).thenAnswer((_) async => TestFixtures.upcomingAppointment);

      final result = await reminderViewModel.confirmAppointment();

      expect(result, isTrue);
      verify(
        () => mockNotificationRepository.scheduleReminderForAppointment(
          TestFixtures.upcomingAppointment,
        ),
      ).called(1);
    });

    test(
      'confirmAppointment() retorna false si bookAppointment lanza excepción',
      () async {
        viewModel.selectDoctor(TestFixtures.doctor1);

        when(
          () => mockRepository.bookAppointment(
            doctor: any(named: 'doctor'),
            dateTime: any(named: 'dateTime'),
            patientId: any(named: 'patientId'),
            reason: any(named: 'reason'),
          ),
        ).thenThrow(Exception('Error al agendar'));

        final result = await viewModel.confirmAppointment();

        expect(result, isFalse);
      },
    );

    test('selectDate y loadAvailableSlots actualizan slots y categorizan manana y tarde', () async {
      when(() => mockRepository.getAvailableDoctors())
          .thenAnswer((_) async => [TestFixtures.doctor1]);
      when(() => mockRepository.getSpecialties())
          .thenAnswer((_) async => ['Cardiología']);
      when(
        () => mockRepository.getAvailableSlots(
          doctorId: any(named: 'doctorId'),
          date: any(named: 'date'),
        ),
      ).thenAnswer(
        (_) async => const [
          TimeSlot(startTime: '08:30', endTime: '09:00', isAvailable: true),
          TimeSlot(startTime: '10:00', endTime: '10:30', isAvailable: false),
          TimeSlot(startTime: '14:30', endTime: '15:00', isAvailable: true),
        ],
      );

      await viewModel.load();

      expect(viewModel.availableSlots, hasLength(3));
      expect(viewModel.morningSlots, hasLength(2));
      expect(viewModel.afternoonSlots, hasLength(1));

      viewModel.selectDate(DateTime(2026, 8, 25));
      expect(viewModel.selectedDate, equals(DateTime(2026, 8, 25)));
      expect(viewModel.formattedSelectedDate, equals('25 / 08 / 2026'));
    });

    test('confirmAppointment() properly manages LoadingStatus (loading -> success)', () async {
      viewModel.selectDoctor(TestFixtures.doctor1);
      viewModel.selectTime('11:00 HS');

      when(
        () => mockRepository.bookAppointment(
          doctor: any(named: 'doctor'),
          dateTime: any(named: 'dateTime'),
          reason: any(named: 'reason'),
          patientId: any(named: 'patientId'),
        ),
      ).thenAnswer((_) async => TestFixtures.upcomingAppointment);

      expect(viewModel.bookingStatus, equals(LoadingStatus.initial));

      final future = viewModel.confirmAppointment(reason: 'Chequeo');
      final result = await future;

      expect(result, isTrue);
      expect(viewModel.bookingStatus, equals(LoadingStatus.success));
    });

    test('confirmAppointment() sets LoadingStatus.error on failure', () async {
      viewModel.selectDoctor(TestFixtures.doctor1);

      when(
        () => mockRepository.bookAppointment(
          doctor: any(named: 'doctor'),
          dateTime: any(named: 'dateTime'),
          reason: any(named: 'reason'),
          patientId: any(named: 'patientId'),
        ),
      ).thenThrow(Exception('Error de red'));

      final result = await viewModel.confirmAppointment();

      expect(result, isFalse);
      expect(viewModel.bookingStatus, equals(LoadingStatus.error));
    });

    test('cancelAppointment() manages cancellation LoadingStatus and cancels reminder', () async {
      when(() => mockRepository.cancelAppointment('app-1')).thenAnswer(
        (_) async => TestFixtures.upcomingAppointment.copyWith(
          status: AppointmentStatus.cancelled,
          isUpcoming: false,
        ),
      );

      final result = await viewModel.cancelAppointment('app-1');

      expect(result, isTrue);
      expect(viewModel.bookingStatus, equals(LoadingStatus.success));
      verify(
        () => mockNotificationRepository.cancelAppointmentReminder('app-1'),
      ).called(1);
    });

    test('reset() limpia médicos, especialidades, selección y restaura estado inicial', () async {
      when(
        () => mockRepository.getAvailableDoctors(),
      ).thenAnswer((_) async => [TestFixtures.doctor1, TestFixtures.doctor2]);
      when(() => mockRepository.getSpecialties())
          .thenAnswer((_) async => ['Cardiología', 'Dermatología']);
      when(
        () => mockRepository.getAvailableSlots(
          doctorId: any(named: 'doctorId'),
          date: any(named: 'date'),
        ),
      ).thenAnswer(
        (_) async => [
          const TimeSlot(
            startTime: '10:00',
            endTime: '10:30',
            isAvailable: true,
          ),
        ],
      );

      await viewModel.load();
      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.doctors, isNotEmpty);
      expect(viewModel.specialties, isNotEmpty);
      expect(viewModel.selectedDoctor, isNotNull);
      expect(viewModel.timeSlots, isNotEmpty);

      viewModel.reset();

      expect(viewModel.status, equals(LoadingStatus.loading));
      expect(viewModel.bookingStatus, equals(LoadingStatus.initial));
      expect(viewModel.doctors, isEmpty);
      expect(viewModel.specialties, isEmpty);
      expect(viewModel.selectedDoctor, isNull);
      expect(viewModel.selectedSpecialty, isNull);
      expect(viewModel.timeSlots, isEmpty);
      expect(viewModel.selectedTime, equals('09:00 HS'));
      expect(viewModel.errorMessage, isNull);
      expect(viewModel.bookingErrorMessage, isNull);
    });

    test('E08: confirmAppointment() y cancelAppointment() notifican listeners en finally ante TimeoutException', () async {
      viewModel.selectDoctor(TestFixtures.doctor1);
      var notifyCount = 0;
      viewModel.addListener(() => notifyCount++);

      when(
        () => mockRepository.bookAppointment(
          doctor: any(named: 'doctor'),
          dateTime: any(named: 'dateTime'),
          patientId: any(named: 'patientId'),
          reason: any(named: 'reason'),
        ),
      ).thenThrow(TimeoutException('timeout'));

      final booked = await viewModel.confirmAppointment();
      expect(booked, isFalse);
      expect(viewModel.bookingStatus, equals(LoadingStatus.error));
      expect(notifyCount, greaterThanOrEqualTo(2));

      notifyCount = 0;
      when(() => mockRepository.cancelAppointment('app-1'))
          .thenThrow(TimeoutException('timeout'));

      final cancelled = await viewModel.cancelAppointment('app-1');
      expect(cancelled, isFalse);
      expect(viewModel.bookingStatus, equals(LoadingStatus.error));
      expect(notifyCount, greaterThanOrEqualTo(2));
    });

    test('E09: muestra mensaje amigable cuando expira el timeout en load y confirmAppointment', () async {
      final slowVm = AppointmentViewModel(
        repository: mockRepository,
        notificationRepository: mockNotificationRepository,
        requestTimeout: const Duration(milliseconds: 15),
      );

      when(() => mockRepository.getSpecialties())
          .thenAnswer((_) async => const ['Cardiología']);
      when(() => mockRepository.getAvailableDoctors()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return [TestFixtures.doctor1];
      });

      await slowVm.load();
      expect(slowVm.status, equals(LoadingStatus.error));
      expect(
        slowVm.errorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );

      slowVm.selectDoctor(TestFixtures.doctor1);
      when(
        () => mockRepository.bookAppointment(
          doctor: any(named: 'doctor'),
          dateTime: any(named: 'dateTime'),
          patientId: any(named: 'patientId'),
          reason: any(named: 'reason'),
        ),
      ).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return TestFixtures.upcomingAppointment;
      });

      final booked = await slowVm.confirmAppointment();
      expect(booked, isFalse);
      expect(slowVm.bookingStatus, equals(LoadingStatus.error));
      expect(
        slowVm.bookingErrorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );
    });

    test(
      'C07: requestReminderPermissionIfNeeded no re-solicita si ya hay permiso',
      () async {
        when(() => mockNotificationRepository.areNotificationsEnabled())
            .thenAnswer((_) async => true);

        final granted = await viewModel.requestReminderPermissionIfNeeded();

        expect(granted, isTrue);
        expect(viewModel.lastReminderPermissionGranted, isTrue);
        verifyNever(
          () => mockNotificationRepository.requestNotificationPermission(),
        );
      },
    );

    test('C07: requestReminderPermissionIfNeeded solicita permiso cuando falta y degrada elegantemente si se rechaza', () async {
      when(() => mockNotificationRepository.areNotificationsEnabled())
          .thenAnswer((_) async => false);
      when(() => mockNotificationRepository.requestNotificationPermission())
          .thenAnswer((_) async => false);

      final granted = await viewModel.requestReminderPermissionIfNeeded();

      expect(granted, isFalse);
      expect(viewModel.lastReminderPermissionGranted, isFalse);
      verify(() => mockNotificationRepository.requestNotificationPermission())
          .called(1);

      viewModel.resetBookingStatus();
      expect(viewModel.lastReminderPermissionGranted, isTrue);
    });
  });
}
