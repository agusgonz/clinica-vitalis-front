import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/local/database_helper.dart';
import 'package:clinica_vitalis_app/data/local/notifications_dao.dart';
import 'package:clinica_vitalis_app/data/network/api_client.dart';
import 'package:clinica_vitalis_app/data/repositories/notification_repository.dart';
import 'package:clinica_vitalis_app/data/services/firebase_push_service.dart';
import 'package:clinica_vitalis_app/data/services/http_notification_service.dart';
import 'package:clinica_vitalis_app/data/services/local_notification_service.dart';
import 'package:clinica_vitalis_app/data/services/notification_service_contract.dart';
import 'package:clinica_vitalis_app/domain/models/app_notification.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/fake_notification_service.dart';
import '../../helpers/fake_reminder_service.dart';
import '../../helpers/mocks.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('NotificationRepository', () {
    late MockNotificationService mockService;
    late NotificationRepository repository;

    final rawNotifications = [
      {
        'id': 'notif_1',
        'title': 'Turno Recordatorio',
        'message': 'Hoy 10:30 hs',
        'date': 'Hace 10 minutos',
        'is_read': false,
        'type': 'appointmentReminder',
      },
      {
        'id': 'notif_2',
        'title': 'Resultado Disponible',
        'message': 'Análisis de sangre',
        'date': 'Ayer',
        'is_read': true,
        'type': 'resultAvailable',
      },
      {
        'id': 'notif_3',
        'title': 'Aviso Clínica',
        'message': 'Nuevo horario',
        'date': 'Hace 3 días',
        'is_read': false,
        'type': 'other_type',
      },
    ];

    setUp(() {
      mockService = MockNotificationService();
      repository = NotificationRepository(service: mockService);
    });

    test('mapea los tipos de notificación incluyendo fallback a NotificationType.general', () async {
      when(() => mockService.getNotifications())
          .thenAnswer((_) async => rawNotifications);

      final result = await repository.getNotifications();

      expect(result, hasLength(3));
      expect(result[0].type, equals(NotificationType.appointmentReminder));
      expect(result[1].type, equals(NotificationType.resultAvailable));
      expect(result[2].type, equals(NotificationType.general));
    });

    test('retorna el conteo correcto de notificaciones no leídas', () async {
      when(() => mockService.getNotifications())
          .thenAnswer((_) async => rawNotifications);

      final unreadCount = await repository.getUnreadCount();

      expect(unreadCount, equals(2));
    });

    test(
      'guarda en caché las notificaciones después de la primera consulta',
      () async {
        when(() => mockService.getNotifications())
            .thenAnswer((_) async => rawNotifications);

        final first = await repository.getNotifications();
        final second = await repository.getNotifications();

        expect(identical(first, second), isTrue);
        verify(() => mockService.getNotifications()).called(1);
      },
    );

    test(
      'forceRefresh: true invalida la caché y consulta nuevamente al servicio',
      () async {
        when(() => mockService.getNotifications())
            .thenAnswer((_) async => rawNotifications);

        await repository.getNotifications();
        await repository.getNotifications(forceRefresh: true);

        verify(() => mockService.getNotifications()).called(2);
      },
    );

    test(
      'markAsRead invoca al servicio y actualiza la entidad en caché',
      () async {
        when(() => mockService.getNotifications())
            .thenAnswer((_) async => rawNotifications);
        when(() => mockService.markAsRead('notif_1'))
            .thenAnswer((_) async => {'id': 'notif_1', 'is_read': true});

        final notifications = await repository.getNotifications();
        expect(
          notifications.firstWhere((n) => n.id == 'notif_1').isRead,
          isFalse,
        );

        await repository.markAsRead('notif_1');

        verify(() => mockService.markAsRead('notif_1')).called(1);
        expect(
          notifications.firstWhere((n) => n.id == 'notif_1').isRead,
          isTrue,
        );
      },
    );

    test('clearCache purga la caché en memoria', () async {
      when(() => mockService.getNotifications())
          .thenAnswer((_) async => rawNotifications);

      await repository.getNotifications();
      repository.clearCache();
      await repository.getNotifications();

      verify(() => mockService.getNotifications()).called(2);
    });

    test(
      'retorna notificaciones por defecto cuando el servicio lanza excepción',
      () async {
        when(() => mockService.getNotifications())
            .thenThrow(Exception('Error'));

        final notifications = await repository.getNotifications();
        expect(notifications, hasLength(2));
        expect(notifications[0].id, equals('notif_1'));
      },
    );

    test('requestNotificationPermission delega en LocalNotificationService y retorna true cuando es concedido', () async {
      final mockLocalService = MockLocalNotificationService();
      when(() => mockLocalService.requestPermission())
          .thenAnswer((_) async => true);

      final repo = NotificationRepository(
        service: mockService,
        localNotificationService: mockLocalService,
      );

      final result = await repo.requestNotificationPermission();

      expect(result, isTrue);
      verify(() => mockLocalService.requestPermission()).called(1);
    });

    test('requestNotificationPermission retorna false cuando el permiso es denegado', () async {
      final mockLocalService = MockLocalNotificationService();
      when(() => mockLocalService.requestPermission())
          .thenAnswer((_) async => false);

      final repo = NotificationRepository(
        service: mockService,
        localNotificationService: mockLocalService,
      );

      final result = await repo.requestNotificationPermission();

      expect(result, isFalse);
    });

    test('requestNotificationPermission propaga error de plataforma cuando LocalNotificationService falla', () async {
      final mockLocalService = MockLocalNotificationService();
      when(() => mockLocalService.requestPermission())
          .thenThrow(Exception('Platform error'));

      final repo = NotificationRepository(
        service: mockService,
        localNotificationService: mockLocalService,
      );

      expect(() => repo.requestNotificationPermission(), throwsException);
    });

    test(
      'areNotificationsEnabled delega en LocalNotificationService',
      () async {
        final mockLocalService = MockLocalNotificationService();
        when(() => mockLocalService.isAllowed()).thenAnswer((_) async => true);

        final repo = NotificationRepository(
          service: mockService,
          localNotificationService: mockLocalService,
        );

        final result = await repo.areNotificationsEnabled();

        expect(result, isTrue);
        verify(() => mockLocalService.isAllowed()).called(1);
      },
    );

    test('generateNotificationId produce un entero positivo de 32 bits determinista', () {
      final id1 = repository.generateNotificationId('app-001');
      final id2 = repository.generateNotificationId('app-001');
      final id3 = repository.generateNotificationId('app-002');

      expect(id1, equals(id2));
      expect(id1, greaterThanOrEqualTo(0));
      expect(id1, lessThanOrEqualTo(0x7FFFFFFF));
      expect(id1 == id3, isFalse);
    });

    test('scheduleAppointmentReminder genera ID determinista y delega en LocalNotificationService', () async {
      final mockLocalService = MockLocalNotificationService();
      final scheduledDate = DateTime.now().add(const Duration(days: 1));
      final expectedId = repository.generateNotificationId('app-001');

      when(
        () => mockLocalService.scheduleAppointmentReminder(
          id: expectedId,
          title: 'Recordatorio',
          body: 'Cita médica',
          scheduledDate: scheduledDate,
          payload: 'app-001',
        ),
      ).thenAnswer((_) async => true);

      final repo = NotificationRepository(
        service: mockService,
        localNotificationService: mockLocalService,
      );

      final result = await repo.scheduleAppointmentReminder(
        appointmentId: 'app-001',
        title: 'Recordatorio',
        body: 'Cita médica',
        scheduledDate: scheduledDate,
        payload: 'app-001',
      );

      expect(result, isTrue);
      verify(
        () => mockLocalService.scheduleAppointmentReminder(
          id: expectedId,
          title: 'Recordatorio',
          body: 'Cita médica',
          scheduledDate: scheduledDate,
          payload: 'app-001',
        ),
      ).called(1);
    });

    test('cancelAppointmentReminder genera ID determinista y delega en cancelNotification', () async {
      final mockLocalService = MockLocalNotificationService();
      final expectedId = repository.generateNotificationId('app-001');

      when(() => mockLocalService.cancelNotification(expectedId))
          .thenAnswer((_) async {});

      final repo = NotificationRepository(
        service: mockService,
        localNotificationService: mockLocalService,
      );

      await repo.cancelAppointmentReminder('app-001');

      verify(() => mockLocalService.cancelNotification(expectedId)).called(1);
    });

    group('registerDeviceToken', () {
      test(
        'sincroniza token provisto explicitamente con el servicio',
        () async {
          const token = 'explicit_token_123';
          when(() => mockService.registerDeviceToken(token, device: 'Android'))
              .thenAnswer((_) async => {'success': true});

          final result = await repository.registerDeviceToken(
            token: token,
            device: 'Android',
          );

          expect(result, isTrue);
          verify(
            () => mockService.registerDeviceToken(token, device: 'Android'),
          ).called(1);
        },
      );

      test('obtiene token desde FirebasePushService cuando no se pasa un token explicito', () async {
        final mockPushService = MockFirebasePushService();
        const fetchedToken = 'fetched_fcm_token';

        when(() => mockPushService.getToken())
            .thenAnswer((_) async => fetchedToken);
        when(() => mockService.registerDeviceToken(fetchedToken, device: null))
            .thenAnswer((_) async => {'success': true});

        final repo = NotificationRepository(
          service: mockService,
          firebasePushService: mockPushService,
        );

        final result = await repo.registerDeviceToken();

        expect(result, isTrue);
        verify(() => mockPushService.getToken()).called(1);
        verify(
          () => mockService.registerDeviceToken(fetchedToken, device: null),
        ).called(1);
      });

      test('retorna false si el token obtenido es nulo o vacio', () async {
        final mockPushService = MockFirebasePushService();
        when(() => mockPushService.getToken()).thenAnswer((_) async => null);

        final repo = NotificationRepository(
          service: mockService,
          firebasePushService: mockPushService,
        );

        final result = await repo.registerDeviceToken();

        expect(result, isFalse);
        verifyZeroInteractions(mockService);
      });

      test('retorna false si el servicio lanza excepcion', () async {
        const token = 'error_token';
        when(() => mockService.registerDeviceToken(token, device: null))
            .thenThrow(Exception('Network error'));

        final result = await repository.registerDeviceToken(token: token);

        expect(result, isFalse);
      });
    });

    group('unregisterDeviceToken', () {
      test('revoca token provisto explicitamente con el servicio', () async {
        const token = 'explicit_token_123';
        when(() => mockService.unregisterDeviceToken(token: token))
            .thenAnswer((_) async => {'success': true});

        final result = await repository.unregisterDeviceToken(token: token);

        expect(result, isTrue);
        verify(() => mockService.unregisterDeviceToken(token: token)).called(1);
      });

      test(
        'retorna false si el servicio lanza excepcion en unregister',
        () async {
          const token = 'error_token';
          when(() => mockService.unregisterDeviceToken(token: token))
              .thenThrow(Exception('Network error'));

          final result = await repository.unregisterDeviceToken(token: token);

          expect(result, isFalse);
        },
      );
    });

    group('scheduleReminderForAppointment', () {
      test('scheduleReminderForAppointment calcula 24h antes y delega correctamente', () async {
        final mockLocalService = MockLocalNotificationService();
        final repo = NotificationRepository(
          service: mockService,
          localNotificationService: mockLocalService,
        );

        final futureTime = DateTime.now().add(const Duration(days: 2));
        final formattedDate =
            '${futureTime.day.toString().padLeft(2, '0')} / ${futureTime.month.toString().padLeft(2, '0')} / ${futureTime.year} - 10:30 HS';

        final appointment = Appointment(
          id: 'app-999',
          doctor: const Doctor(
            id: 'doc_1',
            name: 'Dr. House',
            specialty: 'Diagnóstico',
            branch: 'Sede Central',
            photoUrl: '',
          ),
          dateTime: formattedDate,
          office: '101',
          branch: 'Sede Central',
          status: AppointmentStatus.booked,
        );

        final expectedReminderDate = appointment.reminderDate!;
        final expectedId = repo.generateNotificationId('app-999');

        when(
          () => mockLocalService.scheduleAppointmentReminder(
            id: expectedId,
            title: any(named: 'title'),
            body: any(named: 'body'),
            scheduledDate: any(named: 'scheduledDate'),
            payload: 'app-999',
          ),
        ).thenAnswer((_) async => true);

        final result = await repo.scheduleReminderForAppointment(appointment);

        expect(result, isTrue);
        verify(
          () => mockLocalService.scheduleAppointmentReminder(
            id: expectedId,
            title: 'Recordatorio de Turno',
            body: any(named: 'body'),
            scheduledDate: expectedReminderDate,
            payload: 'app-999',
          ),
        ).called(1);
      });

      test('scheduleReminderForAppointment rechaza fechas pasadas en dominio', () async {
        final mockLocalService = MockLocalNotificationService();
        final repo = NotificationRepository(
          service: mockService,
          localNotificationService: mockLocalService,
        );

        final pastTime = DateTime.now().subtract(const Duration(hours: 1));
        final formattedDate =
            '${pastTime.day.toString().padLeft(2, '0')} / ${pastTime.month.toString().padLeft(2, '0')} / ${pastTime.year} - 10:30 HS';

        final appointment = Appointment(
          id: 'app-past',
          doctor: const Doctor(
            id: 'doc_1',
            name: 'Dr. House',
            specialty: 'Diagnóstico',
            branch: 'Sede Central',
            photoUrl: '',
          ),
          dateTime: formattedDate,
          office: '101',
          branch: 'Sede Central',
          status: AppointmentStatus.booked,
        );

        final result = await repo.scheduleReminderForAppointment(appointment);

        expect(result, isFalse);
        verifyNever(
          () => mockLocalService.scheduleAppointmentReminder(
            id: any(named: 'id'),
            title: any(named: 'title'),
            body: any(named: 'body'),
            scheduledDate: any(named: 'scheduledDate'),
            payload: any(named: 'payload'),
          ),
        );
      });
    });

    test('clearCache resets cached notifications', () async {
      when(() => mockService.getNotifications())
          .thenAnswer((_) async => rawNotifications);

      await repository.getNotifications();
      repository.clearCache();
      await repository.getNotifications();

      verify(() => mockService.getNotifications()).called(2);
    });

    test('NotificationRepository accepts ILocalNotificationService without concrete LocalNotificationService', () async {
      final fixedClock = FixedClock(DateTime(2026, 11, 20, 10, 0));
      final fakeLocal = FakeNotificationService(clock: fixedClock);
      expect(fakeLocal, isA<ILocalNotificationService>());
      expect(LocalNotificationService(), isA<ILocalNotificationService>());

      final repo = NotificationRepository(
        service: mockService,
        localNotificationService: fakeLocal,
        clock: fixedClock,
      );

      final scheduled = await repo.scheduleAppointmentReminder(
        appointmentId: 'app-c03',
        title: 'Recordatorio',
        body: 'Consulta mañana',
        scheduledDate: DateTime(2026, 11, 21, 10, 0),
        payload: 'app-c03',
      );

      expect(scheduled, isTrue);
      expect(fakeLocal.scheduledReminders, hasLength(1));

      await repo.cancelAppointmentReminder('app-c03');
      expect(fakeLocal.scheduledReminders, isEmpty);
    });

    test('NotificationRepository delegates reminder scheduling and cancellation to ReminderService', () async {
      final fixedClock = FixedClock(DateTime(2026, 11, 20, 10, 0));
      final fakeReminder = FakeReminderService(clock: fixedClock);
      final repo = NotificationRepository(
        service: mockService,
        reminderService: fakeReminder,
        clock: fixedClock,
      );

      final scheduled = await repo.scheduleAppointmentReminder(
        appointmentId: 'app-c05',
        title: 'Recordatorio',
        body: 'Consulta mañana',
        scheduledDate: DateTime(2026, 11, 21, 10, 0),
        payload: 'app-c05',
      );

      expect(scheduled, isTrue);
      expect(fakeReminder.scheduledReminders, hasLength(1));

      await repo.cancelAppointmentReminder('app-c05');
      expect(fakeReminder.scheduledReminders, isEmpty);
      expect(
        fakeReminder.cancelledIds,
        contains(repo.generateNotificationId('app-c05')),
      );
    });

    group('Local SQLite inbox with HttpNotificationService (C06)', () {
      late DatabaseHelper dbHelper;
      late NotificationsDao notificationsDao;
      late FixedClock fixedClock;
      late FakeReminderService fakeReminder;
      late NotificationRepository localInboxRepo;

      setUp(() async {
        fixedClock = FixedClock(DateTime(2026, 11, 20, 10, 0));
        dbHelper = DatabaseHelper(
          factory: databaseFactoryFfi,
          databaseName: inMemoryDatabasePath,
          singleInstance: false,
          isWebOverride: false,
        );
        await dbHelper.database;
        notificationsDao = NotificationsDao(dbHelper);
        fakeReminder = FakeReminderService(clock: fixedClock);

        final httpService = HttpNotificationService(
          apiClient: ApiClient(baseUrl: 'http://localhost:3000/api/v1'),
        );
        localInboxRepo = NotificationRepository(
          service: httpService,
          reminderService: fakeReminder,
          notificationsDao: notificationsDao,
          clock: fixedClock,
        );
      });

      tearDown(() async {
        await dbHelper.close();
      });

      test('returns empty list instead of wiping SQLite or returning mock defaults when inbox is empty', () async {
        final result = await localInboxRepo.getNotifications();
        expect(result, isEmpty);
      });

      test('feeds notifications_inbox from scheduled reminders, foreground/background FCM, and persists isRead locally', () async {
        // 1. Schedule appointment reminder -> persisted in SQLite inbox
        const appointment = Appointment(
          id: 'app-700',
          doctor: Doctor(
            id: 'doc-1',
            name: 'Dr. Favaloro',
            specialty: 'Cardiología',
            branch: 'Sede Central',
            photoUrl: '',
          ),
          dateTime: '22 / 11 / 2026 - 11:00 HS',
          office: '202',
          branch: 'Sede Central',
          status: AppointmentStatus.booked,
        );

        final scheduled = await localInboxRepo.scheduleReminderForAppointment(
          appointment,
        );
        expect(scheduled, isTrue);

        // 2. Foreground push arrives
        const fgMessage = RemoteMessage(
          messageId: 'fg-1',
          notification: RemoteNotification(
            title: 'Resultado Disponible',
            body: 'Su hemograma ya está disponible.',
          ),
          data: {'type': 'resultAvailable'},
        );
        await localInboxRepo.recordPushMessage(fgMessage);

        // 3. Background data message arrives in background isolate
        const bgMessage = RemoteMessage(
          messageId: 'bg-1',
          data: {
            'title': 'Llamado a Consultorio',
            'body': 'Consultorio 202 listo.',
            'appointment_id': 'app-700',
          },
        );
        await persistBackgroundFcmMessage(
          bgMessage,
          notificationsDao: notificationsDao,
          clock: FixedClock(DateTime(2026, 11, 20, 10, 5)),
        );

        final inbox = await localInboxRepo.getNotifications(forceRefresh: true);
        expect(inbox, hasLength(3));
        expect(
          inbox.map((n) => n.id),
          containsAll(['reminder_app-700', 'fg-1', 'bg-1']),
        );
        expect(await localInboxRepo.getUnreadCount(), equals(3));

        // 4. Mark as read locally and verify persistence across cache clear
        await localInboxRepo.markAsRead('fg-1');
        expect(await localInboxRepo.getUnreadCount(), equals(2));

        localInboxRepo.clearCache();
        final reloaded = await localInboxRepo.getNotifications();
        expect(reloaded.firstWhere((n) => n.id == 'fg-1').isRead, isTrue);

        // 5. Cancel reminder removes reminder item from SQLite inbox
        await localInboxRepo.cancelAppointmentReminder('app-700');
        localInboxRepo.clearCache();
        final afterCancel = await localInboxRepo.getNotifications();
        expect(afterCancel.any((n) => n.id == 'reminder_app-700'), isFalse);
        expect(afterCancel, hasLength(2));
      });
    });
  });
}
