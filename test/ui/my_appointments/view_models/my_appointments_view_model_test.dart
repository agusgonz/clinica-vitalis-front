import 'package:clinica_vitalis_app/core/services/clinical_event_bus.dart';
import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/my_appointments/view_models/my_appointments_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('MyAppointmentsViewModel', () {
    late MockAppointmentRepository mockRepository;
    late MockNotificationRepository mockNotificationRepository;
    late MyAppointmentsViewModel viewModel;

    setUp(() {
      mockRepository = MockAppointmentRepository();
      mockNotificationRepository = MockNotificationRepository();

      when(() => mockNotificationRepository.cancelAppointmentReminder(any()))
          .thenAnswer((_) async {});

      viewModel = MyAppointmentsViewModel(
        repository: mockRepository,
        notificationRepository: mockNotificationRepository,
      );
    });

    test('tiene los valores por defecto esperados al inicializarse', () {
      expect(viewModel.status, equals(LoadingStatus.loading));
      expect(viewModel.appointments, isEmpty);
    });

    test(
      'load() obtiene los turnos agendados y pasa a LoadingStatus.success',
      () async {
        when(() => mockRepository.getScheduledAppointments()).thenAnswer(
          (_) async => [
            TestFixtures.upcomingAppointment,
            TestFixtures.finishedAppointment,
          ],
        );

        await viewModel.load();

        expect(viewModel.status, equals(LoadingStatus.success));
        expect(viewModel.appointments, hasLength(2));
        expect(
          viewModel.appointments.first,
          equals(TestFixtures.upcomingAppointment),
        );
      },
    );

    test(
      'load() asigna LoadingStatus.error cuando ocurre una excepción',
      () async {
        when(() => mockRepository.getScheduledAppointments())
            .thenThrow(Exception('Error de red'));

        await viewModel.load();

        expect(viewModel.status, equals(LoadingStatus.error));
        expect(viewModel.appointments, isEmpty);
      },
    );

    test('upcomingAppointments y pastAppointments separan correctamente segun estado y fecha', () async {
      when(() => mockRepository.getScheduledAppointments()).thenAnswer(
        (_) async => [
          TestFixtures.upcomingAppointment,
          TestFixtures.finishedAppointment,
        ],
      );

      await viewModel.load();

      expect(
        viewModel.upcomingAppointments,
        equals([TestFixtures.upcomingAppointment]),
      );
      expect(
        viewModel.pastAppointments,
        equals([TestFixtures.finishedAppointment]),
      );
    });

    test('cancelAppointment() updates actionStatus, reloads appointments and cancels notification', () async {
      when(() => mockRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      await viewModel.load();

      when(() => mockRepository.cancelAppointment('app-1')).thenAnswer(
        (_) async => TestFixtures.upcomingAppointment.copyWith(
          status: AppointmentStatus.cancelled,
          isUpcoming: false,
        ),
      );
      when(() => mockRepository.getScheduledAppointments()).thenAnswer(
        (_) async => [
          TestFixtures.upcomingAppointment.copyWith(isUpcoming: false),
        ],
      );

      expect(viewModel.actionStatus, equals(LoadingStatus.initial));

      final success = await viewModel.cancelAppointment('app-1');

      expect(success, isTrue);
      expect(viewModel.actionStatus, equals(LoadingStatus.success));
      verify(() => mockRepository.cancelAppointment('app-1')).called(1);
      verify(
        () => mockNotificationRepository.cancelAppointmentReminder('app-1'),
      ).called(1);
    });

    test('cancelAppointment works safely when NotificationRepository is not provided', () async {
      final standaloneViewModel = MyAppointmentsViewModel(
        repository: mockRepository,
      );
      when(() => mockRepository.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(
        () => mockRepository.cancelAppointment(
          TestFixtures.upcomingAppointment.id,
        ),
      ).thenAnswer(
        (_) async => TestFixtures.upcomingAppointment.copyWith(
          status: AppointmentStatus.cancelled,
          isUpcoming: false,
        ),
      );

      await standaloneViewModel.load();
      final result = await standaloneViewModel.cancelAppointment(
        TestFixtures.upcomingAppointment.id,
      );

      expect(result, isTrue);
      verify(
        () => mockRepository.cancelAppointment(
          TestFixtures.upcomingAppointment.id,
        ),
      ).called(1);
    });

    test(
      'cancelAppointment() handles error by setting actionStatus error',
      () async {
        when(() => mockRepository.cancelAppointment('app-1'))
            .thenThrow(Exception('Fallo al cancelar'));

        final success = await viewModel.cancelAppointment('app-1');

        expect(success, isFalse);
        expect(viewModel.actionStatus, equals(LoadingStatus.error));
      },
    );

    test('ExternalSyncRequested triggers silent forceRefresh and preserves cached data on error', () async {
      final eventBus = ClinicalEventBus();
      final syncedVm = MyAppointmentsViewModel(
        repository: mockRepository,
        notificationRepository: mockNotificationRepository,
        eventBus: eventBus,
      );

      when(
        () => mockRepository.getScheduledAppointments(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.upcomingAppointment]);

      await syncedVm.load();
      expect(syncedVm.appointments, hasLength(1));

      when(() => mockRepository.getScheduledAppointments(forceRefresh: true))
          .thenAnswer(
            (_) async => [
              TestFixtures.upcomingAppointment,
              TestFixtures.finishedAppointment,
            ],
          );

      eventBus.emit(const ExternalSyncRequested(source: 'fcm'));
      await Future<void>.delayed(const Duration(milliseconds: 25));

      expect(syncedVm.status, equals(LoadingStatus.success));
      expect(syncedVm.appointments, hasLength(2));

      when(() => mockRepository.getScheduledAppointments(forceRefresh: true))
          .thenThrow(Exception('Offline error'));

      await syncedVm.load(forceRefresh: true, silent: true);

      expect(syncedVm.status, equals(LoadingStatus.success));
      expect(syncedVm.appointments, hasLength(2));

      syncedVm.dispose();
      await eventBus.dispose();
    });
  });
}
