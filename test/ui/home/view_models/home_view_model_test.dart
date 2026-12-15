import 'dart:async';

import 'package:clinica_vitalis_app/core/services/clinical_event_bus.dart';
import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/home/view_models/home_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/platform_fakes.dart';

void main() {
  group('HomeViewModel', () {
    late MockPatientRepository mockPatientRepo;
    late MockNotificationRepository mockNotificationRepo;
    late MockAppointmentRepository mockAppointmentRepo;
    late MockMedicalHistoryRepository mockMedicalHistoryRepo;
    late MockMedicalProblemRepository mockMedicalProblemRepo;
    late HomeViewModel viewModel;

    setUp(() {
      mockPatientRepo = MockPatientRepository();
      mockNotificationRepo = MockNotificationRepository();
      mockAppointmentRepo = MockAppointmentRepository();
      mockMedicalHistoryRepo = MockMedicalHistoryRepository();
      mockMedicalProblemRepo = MockMedicalProblemRepository();

      when(
        () => mockNotificationRepo.registerDeviceToken(
          token: any(named: 'token'),
          device: any(named: 'device'),
        ),
      ).thenAnswer((_) async => true);

      viewModel = HomeViewModel(
        patientRepository: mockPatientRepo,
        notificationRepository: mockNotificationRepo,
        appointmentRepository: mockAppointmentRepo,
        medicalHistoryRepository: mockMedicalHistoryRepo,
        medicalProblemRepository: mockMedicalProblemRepo,
      );
    });

    test(
      'mantiene los datos en caché y habilita banner al quedar sin red',
      () async {
        final connectivityChanges = StreamController<bool>();
        final offlineCapabilities = FakeCapabilities(
          connectivityChanges: connectivityChanges.stream,
          currentConnectivity: false,
        );
        final offlineViewModel = HomeViewModel(
          patientRepository: mockPatientRepo,
          notificationRepository: mockNotificationRepo,
          appointmentRepository: mockAppointmentRepo,
          medicalHistoryRepository: mockMedicalHistoryRepo,
          medicalProblemRepository: mockMedicalProblemRepo,
          capabilities: offlineCapabilities,
        );

        when(() => mockPatientRepo.getProfile())
            .thenAnswer((_) async => TestFixtures.patient);
        when(() => mockNotificationRepo.getNotifications())
            .thenAnswer((_) async => TestFixtures.notifications);
        when(() => mockAppointmentRepo.getScheduledAppointments())
            .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
        when(() => mockMedicalHistoryRepo.getLatestEncounter())
            .thenAnswer((_) async => TestFixtures.encounter);
        when(() => mockMedicalProblemRepo.getProblems())
            .thenAnswer((_) async => TestFixtures.medicalProblems);

        await offlineViewModel.load();
        offlineViewModel.startConnectivityMonitoring();
        await Future<void>.delayed(Duration.zero);

        expect(offlineViewModel.hasNetworkConnectivity, isFalse);
        expect(offlineViewModel.shouldShowOfflineBanner, isTrue);

        await offlineViewModel.load(forceRefresh: true);
        verify(() => mockPatientRepo.getProfile()).called(2);

        offlineViewModel.stopConnectivityMonitoring();
        offlineViewModel.dispose();
        await connectivityChanges.close();
      },
    );

    test('T008: resincroniza reactivamente al pasar de desconectado a conectado (Stream<bool>) disparando load(forceRefresh: true)', () async {
      final connectivityChanges = StreamController<bool>();
      final fakeCapabilities = FakeCapabilities(
        connectivityChanges: connectivityChanges.stream,
        currentConnectivity: false,
      );

      final reconnectViewModel = HomeViewModel(
        patientRepository: mockPatientRepo,
        notificationRepository: mockNotificationRepo,
        appointmentRepository: mockAppointmentRepo,
        medicalHistoryRepository: mockMedicalHistoryRepo,
        medicalProblemRepository: mockMedicalProblemRepo,
        capabilities: fakeCapabilities,
      );

      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => TestFixtures.notifications);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => TestFixtures.encounter);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => TestFixtures.medicalProblems);

      await reconnectViewModel.load();
      reconnectViewModel.startConnectivityMonitoring();
      await Future<void>.delayed(Duration.zero);

      expect(reconnectViewModel.hasNetworkConnectivity, isFalse);
      verify(() => mockPatientRepo.getProfile(forceRefresh: false)).called(1);

      connectivityChanges.add(true);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(reconnectViewModel.hasNetworkConnectivity, isTrue);
      verify(() => mockPatientRepo.getProfile(forceRefresh: true)).called(1);

      reconnectViewModel.stopConnectivityMonitoring();
      reconnectViewModel.dispose();
      await connectivityChanges.close();
    });

    test('tiene el estado inicial correcto antes de ejecutar load()', () {
      expect(viewModel.status, equals(LoadingStatus.loading));
      expect(viewModel.patient, isNull);
      expect(viewModel.notifications, isEmpty);
      expect(viewModel.unreadNotificationsCount, equals(0));
      expect(viewModel.unreadCount, equals(0));
      expect(viewModel.upcomingAppointment, isNull);
      expect(viewModel.latestEncounter, isNull);
      expect(viewModel.medicalProblems, isEmpty);
      expect(viewModel.showNotifications, isFalse);
    });

    test('load() carga paciente, notificaciones, próximo turno, último encuentro y problemas médicos exitosamente', () async {
      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => TestFixtures.notifications);
      when(() => mockAppointmentRepo.getScheduledAppointments()).thenAnswer(
        (_) async => [
          TestFixtures.finishedAppointment,
          TestFixtures.upcomingAppointment,
        ],
      );
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => TestFixtures.encounter);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => TestFixtures.medicalProblems);

      final notifiedStatuses = <LoadingStatus>[];
      viewModel.addListener(() => notifiedStatuses.add(viewModel.status));

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.success));
      expect(
        notifiedStatuses,
        equals([LoadingStatus.loading, LoadingStatus.success]),
      );
      expect(viewModel.patient, equals(TestFixtures.patient));
      expect(viewModel.notifications, equals(TestFixtures.notifications));
      // TestFixtures.notifications has 2 unread (notif_1 isRead: false, notif_3 isRead: false)
      expect(viewModel.unreadNotificationsCount, equals(2));
      expect(viewModel.unreadCount, equals(2));
      expect(
        viewModel.upcomingAppointment,
        equals(TestFixtures.upcomingAppointment),
      );
      expect(viewModel.latestEncounter, equals(TestFixtures.encounter));
      expect(viewModel.medicalProblems, equals(TestFixtures.medicalProblems));
    });

    test('markNotificationAsRead() marca una notificación individual como leída y actualiza el conteo', () async {
      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => TestFixtures.notifications);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => []);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => null);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => []);

      await viewModel.load();
      expect(viewModel.unreadCount, equals(2));

      var notifyCount = 0;
      viewModel.addListener(() => notifyCount++);

      viewModel.markNotificationAsRead('notif_1');

      expect(viewModel.unreadCount, equals(1));
      expect(
        viewModel.notifications.firstWhere((n) => n.id == 'notif_1').isRead,
        isTrue,
      );
      expect(notifyCount, equals(1));
    });

    test(
      'markAllNotificationsAsRead() marca todas las notificaciones como leídas',
      () async {
        when(() => mockPatientRepo.getProfile())
            .thenAnswer((_) async => TestFixtures.patient);
        when(() => mockNotificationRepo.getNotifications())
            .thenAnswer((_) async => TestFixtures.notifications);
        when(() => mockAppointmentRepo.getScheduledAppointments())
            .thenAnswer((_) async => []);
        when(() => mockMedicalHistoryRepo.getLatestEncounter())
            .thenAnswer((_) async => null);
        when(() => mockMedicalProblemRepo.getProblems())
            .thenAnswer((_) async => []);

        await viewModel.load();
        expect(viewModel.unreadCount, equals(2));

        var notifyCount = 0;
        viewModel.addListener(() => notifyCount++);

        viewModel.markAllNotificationsAsRead();

        expect(viewModel.unreadCount, equals(0));
        expect(viewModel.notifications.every((n) => n.isRead), isTrue);
        expect(notifyCount, equals(1));
      },
    );

    test('toggleNotifications() al abrir el panel de notificaciones marca todas como leídas automáticamente', () async {
      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => TestFixtures.notifications);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => []);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => null);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => []);

      await viewModel.load();
      expect(viewModel.unreadCount, equals(2));
      expect(viewModel.showNotifications, isFalse);

      viewModel.toggleNotifications();

      expect(viewModel.showNotifications, isTrue);
      expect(viewModel.unreadCount, equals(0));
      expect(viewModel.notifications.every((n) => n.isRead), isTrue);
    });

    test('load() deja upcomingAppointment en null si ningún turno es upcoming y booked', () async {
      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => []);
      when(() => mockAppointmentRepo.getScheduledAppointments()).thenAnswer(
        (_) async => [
          TestFixtures.finishedAppointment,
          TestFixtures.upcomingAppointment.copyWith(
            status: AppointmentStatus.cancelled,
            isUpcoming: false,
          ),
        ],
      );
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => null);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => []);

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.activeAppointmentsCount, equals(0));
      expect(viewModel.upcomingAppointment, isNull);
      expect(viewModel.latestEncounter, isNull);
      expect(viewModel.medicalProblems, isEmpty);
    });

    test('load() deja upcomingAppointment en null si la lista de turnos está vacía', () async {
      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => []);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => []);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => null);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => []);

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.upcomingAppointment, isNull);
    });

    test('load() cambia el estado a LoadingStatus.error si algún repositorio lanza excepción', () async {
      when(() => mockPatientRepo.getProfile())
          .thenThrow(Exception('Error al cargar perfil'));

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.error));
    });

    test('toggleNotifications() alterna showNotifications y notifica a los listeners', () {
      var notifyCount = 0;
      viewModel.addListener(() => notifyCount++);

      expect(viewModel.showNotifications, isFalse);

      viewModel.toggleNotifications();
      expect(viewModel.showNotifications, isTrue);
      expect(notifyCount, equals(1));

      viewModel.toggleNotifications();
      expect(viewModel.showNotifications, isFalse);
      expect(notifyCount, equals(2));
    });

    test('hideNotifications() oculta notificaciones y solo notifica cuando estaba visible', () {
      var notifyCount = 0;
      viewModel.addListener(() => notifyCount++);

      // If already hidden, it should not notify unnecessarily
      viewModel.hideNotifications();
      expect(viewModel.showNotifications, isFalse);
      expect(notifyCount, equals(0));

      // When showing and then hiding, it should notify
      viewModel.toggleNotifications();
      expect(notifyCount, equals(1));

      viewModel.hideNotifications();
      expect(viewModel.showNotifications, isFalse);
      expect(notifyCount, equals(2));
    });

    test(
      'cancelAppointment() cancela la cita, recarga el estado y retorna true',
      () async {
        when(() => mockAppointmentRepo.cancelAppointment('turno_101'))
            .thenAnswer((_) async => TestFixtures.finishedAppointment);
        when(() => mockPatientRepo.getProfile())
            .thenAnswer((_) async => TestFixtures.patient);
        when(() => mockNotificationRepo.getNotifications())
            .thenAnswer((_) async => []);
        when(() => mockAppointmentRepo.getScheduledAppointments())
            .thenAnswer((_) async => []);
        when(() => mockMedicalHistoryRepo.getLatestEncounter())
            .thenAnswer((_) async => null);
        when(() => mockMedicalProblemRepo.getProblems())
            .thenAnswer((_) async => []);
        when(() => mockPatientRepo.getProfile(forceRefresh: true))
            .thenAnswer((_) async => TestFixtures.patient);
        when(() => mockNotificationRepo.getNotifications(forceRefresh: true))
            .thenAnswer((_) async => []);
        when(
          () =>
              mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
        ).thenAnswer((_) async => []);
        when(
          () => mockMedicalHistoryRepo.getLatestEncounter(forceRefresh: true),
        ).thenAnswer((_) async => null);
        when(() => mockMedicalProblemRepo.getProblems(forceRefresh: true))
            .thenAnswer((_) async => []);

        final result = await viewModel.cancelAppointment('turno_101');

        expect(result, isTrue);
        expect(viewModel.appointmentActionStatus, LoadingStatus.success);
        verify(() => mockAppointmentRepo.cancelAppointment('turno_101'))
            .called(1);
      },
    );

    test('cancelAppointment() limpia upcomingAppointment cuando el único turno queda en estado cancelled', () async {
      final cancelledAppointment = TestFixtures.upcomingAppointment.copyWith(
        status: AppointmentStatus.cancelled,
        isUpcoming: false,
      );
      when(() => mockAppointmentRepo.cancelAppointment('turno_101'))
          .thenAnswer((_) async => cancelledAppointment);
      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => []);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => [cancelledAppointment]);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => null);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => []);
      when(() => mockPatientRepo.getProfile(forceRefresh: true))
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications(forceRefresh: true))
          .thenAnswer((_) async => []);
      when(
        () => mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
      ).thenAnswer((_) async => [cancelledAppointment]);
      when(() => mockMedicalHistoryRepo.getLatestEncounter(forceRefresh: true))
          .thenAnswer((_) async => null);
      when(() => mockMedicalProblemRepo.getProblems(forceRefresh: true))
          .thenAnswer((_) async => []);

      final result = await viewModel.cancelAppointment('turno_101');

      expect(result, isTrue);
      expect(viewModel.activeAppointmentsCount, equals(0));
      expect(viewModel.upcomingAppointment, isNull);
    });

    test('cancelAppointment() retorna false cuando ocurre un error en el repositorio', () async {
      when(() => mockAppointmentRepo.cancelAppointment('turno_101'))
          .thenThrow(Exception('Error al cancelar'));

      final result = await viewModel.cancelAppointment('turno_101');

      expect(result, isFalse);
      expect(viewModel.appointmentActionStatus, LoadingStatus.error);
      verify(() => mockAppointmentRepo.cancelAppointment('turno_101'))
          .called(1);
    });

    test('T004: expone lastSyncTime y lastSyncFormatted según el formato reglamentario', () async {
      final syncDate = DateTime(2026, 11, 18, 15, 30);
      when(() => mockAppointmentRepo.getLastSyncTime())
          .thenAnswer((_) async => syncDate);

      when(() => mockPatientRepo.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => TestFixtures.notifications);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => TestFixtures.encounter);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => TestFixtures.medicalProblems);

      await viewModel.load();

      expect(viewModel.lastSyncTime, equals(syncDate));
      expect(
        viewModel.lastSyncFormatted,
        equals('Última sincronización: 18/11/2026 a las 15:30 hs'),
      );
    });

    test('E09: load() y cancelAppointment() exponen mensaje amigable cuando expira el timeout', () async {
      final slowVm = HomeViewModel(
        patientRepository: mockPatientRepo,
        notificationRepository: mockNotificationRepo,
        appointmentRepository: mockAppointmentRepo,
        medicalHistoryRepository: mockMedicalHistoryRepo,
        medicalProblemRepository: mockMedicalProblemRepo,
        requestTimeout: const Duration(milliseconds: 15),
      );

      when(() => mockPatientRepo.getProfile()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 80));
        return TestFixtures.patient;
      });
      when(() => mockNotificationRepo.getNotifications())
          .thenAnswer((_) async => TestFixtures.notifications);
      when(() => mockAppointmentRepo.getScheduledAppointments())
          .thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(() => mockMedicalHistoryRepo.getLatestEncounter())
          .thenAnswer((_) async => TestFixtures.encounter);
      when(() => mockMedicalProblemRepo.getProblems())
          .thenAnswer((_) async => TestFixtures.medicalProblems);

      await slowVm.load();
      expect(slowVm.status, equals(LoadingStatus.error));
      expect(
        slowVm.errorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );

      when(() => mockAppointmentRepo.cancelAppointment('turno_101'))
          .thenAnswer((_) async {
            await Future<void>.delayed(const Duration(milliseconds: 80));
            return TestFixtures.upcomingAppointment;
          });

      final cancelled = await slowVm.cancelAppointment('turno_101');
      expect(cancelled, isFalse);
      expect(slowVm.appointmentActionStatus, equals(LoadingStatus.error));
      expect(
        slowVm.errorMessage,
        equals('La conexión es lenta. Por favor, reintenta.'),
      );
      slowVm.dispose();
    });

    test('ExternalSyncRequested refreshes data silently without losing cached state on transient error', () async {
      final eventBus = ClinicalEventBus();
      final syncedVm = HomeViewModel(
        patientRepository: mockPatientRepo,
        notificationRepository: mockNotificationRepo,
        appointmentRepository: mockAppointmentRepo,
        medicalHistoryRepository: mockMedicalHistoryRepo,
        medicalProblemRepository: mockMedicalProblemRepo,
        eventBus: eventBus,
      );

      when(
        () => mockPatientRepo.getProfile(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.patient);
      when(
        () => mockNotificationRepo.getNotifications(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.notifications);
      when(
        () => mockAppointmentRepo.getScheduledAppointments(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(
        () => mockMedicalHistoryRepo.getLatestEncounter(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.encounter);
      when(
        () => mockMedicalProblemRepo.getProblems(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);

      await syncedVm.load();
      expect(syncedVm.status, equals(LoadingStatus.success));
      expect(syncedVm.activeAppointmentsCount, equals(1));

      // Simulate external clinical encounter + cancelled appointment from staff.
      when(
        () => mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
      ).thenAnswer((_) async => [TestFixtures.finishedAppointment]);

      eventBus.emit(const ExternalSyncRequested(source: 'fcm'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(syncedVm.status, equals(LoadingStatus.success));
      expect(syncedVm.activeAppointmentsCount, equals(0));
      expect(syncedVm.upcomingAppointment, isNull);
      verify(() => mockNotificationRepo.registerDeviceToken()).called(1);

      // Transient failure during silent sync preserves existing cached UI.
      when(() => mockPatientRepo.getProfile(forceRefresh: true))
          .thenThrow(Exception('Transient error'));

      eventBus.emit(const ExternalSyncRequested(source: 'fcm'));
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(syncedVm.status, equals(LoadingStatus.success));
      expect(syncedVm.patient, equals(TestFixtures.patient));

      syncedVm.dispose();
      await eventBus.dispose();
    });

    test('startRealtimeSync polls periodically and stopRealtimeSync halts further requests', () async {
      when(
        () => mockPatientRepo.getProfile(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.patient);
      when(
        () => mockNotificationRepo.getNotifications(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.notifications);
      when(
        () => mockAppointmentRepo.getScheduledAppointments(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.upcomingAppointment]);
      when(
        () => mockMedicalHistoryRepo.getLatestEncounter(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.encounter);
      when(
        () => mockMedicalProblemRepo.getProblems(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => TestFixtures.medicalProblems);

      await viewModel.load();
      clearInteractions(mockAppointmentRepo);

      viewModel.startRealtimeSync(
        pollInterval: const Duration(milliseconds: 20),
      );
      await Future<void>.delayed(const Duration(milliseconds: 55));
      viewModel.stopRealtimeSync();

      verify(
        () => mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
      ).called(greaterThanOrEqualTo(1));

      clearInteractions(mockAppointmentRepo);
      await Future<void>.delayed(const Duration(milliseconds: 50));

      verifyNever(
        () => mockAppointmentRepo.getScheduledAppointments(forceRefresh: true),
      );
    });
  });
}
