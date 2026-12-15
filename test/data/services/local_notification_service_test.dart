import 'package:clinica_vitalis_app/data/services/local_notification_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

class MockFlutterLocalNotificationsPlugin extends Mock
    implements FlutterLocalNotificationsPlugin {}

class MockAndroidFlutterLocalNotificationsPlugin extends Mock
    implements AndroidFlutterLocalNotificationsPlugin {}

class MockIOSFlutterLocalNotificationsPlugin extends Mock
    implements IOSFlutterLocalNotificationsPlugin {}

void main() {
  group('LocalNotificationService', () {
    late MockFlutterLocalNotificationsPlugin mockPlugin;
    late MockAndroidFlutterLocalNotificationsPlugin mockAndroidPlugin;
    late MockIOSFlutterLocalNotificationsPlugin mockIosPlugin;
    late LocalNotificationService service;

    setUpAll(() {
      tz.initializeTimeZones();
      registerFallbackValue(const InitializationSettings());
      registerFallbackValue(const NotificationDetails());
      registerFallbackValue(const AndroidNotificationChannel('test', 'test'));
      registerFallbackValue(tz.TZDateTime.now(tz.local));
      registerFallbackValue(AndroidScheduleMode.inexactAllowWhileIdle);
    });

    setUp(() {
      mockPlugin = MockFlutterLocalNotificationsPlugin();
      mockAndroidPlugin = MockAndroidFlutterLocalNotificationsPlugin();
      mockIosPlugin = MockIOSFlutterLocalNotificationsPlugin();

      service = LocalNotificationService(plugin: mockPlugin);
    });

    test('define canales Android con nombres, identificadores e importancias correctas (T006)', () {
      expect(
        LocalNotificationService.appointmentCallsChannel.id,
        equals('turnos_llamados'),
      );
      expect(
        LocalNotificationService.appointmentCallsChannel.name,
        equals('Llamados a Consultorio'),
      );
      expect(
        LocalNotificationService.appointmentCallsChannel.importance,
        equals(Importance.high),
      );

      expect(
        LocalNotificationService.appointmentRemindersChannel.id,
        equals('recordatorios_turnos'),
      );
      expect(
        LocalNotificationService.appointmentRemindersChannel.name,
        equals('Recordatorios de Turnos'),
      );
      expect(
        LocalNotificationService.appointmentRemindersChannel.importance,
        equals(Importance.defaultImportance),
      );
    });

    test(
      'initialize inicializa el plugin y registra ambos canales en Android',
      () async {
        when(
          () => mockPlugin.initialize(
            settings: any(named: 'settings'),
            onDidReceiveNotificationResponse: any(
              named: 'onDidReceiveNotificationResponse',
            ),
          ),
        ).thenAnswer((_) async => true);

        when(
          () => mockPlugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >(),
        ).thenReturn(mockAndroidPlugin);

        when(() => mockAndroidPlugin.createNotificationChannel(any()))
            .thenAnswer((_) async {});

        final result = await service.initialize();

        expect(result, isTrue);
        verify(
          () => mockPlugin.initialize(
            settings: any(named: 'settings'),
            onDidReceiveNotificationResponse: any(
              named: 'onDidReceiveNotificationResponse',
            ),
          ),
        ).called(1);

        verify(
          () => mockAndroidPlugin.createNotificationChannel(
            LocalNotificationService.appointmentCallsChannel,
          ),
        ).called(1);
        verify(
          () => mockAndroidPlugin.createNotificationChannel(
            LocalNotificationService.appointmentRemindersChannel,
          ),
        ).called(1);
      },
    );

    test('initialize configura la zona horaria local a America/Argentina/Buenos_Aires', () async {
      when(
        () => mockPlugin.initialize(
          settings: any(named: 'settings'),
          onDidReceiveNotificationResponse: any(
            named: 'onDidReceiveNotificationResponse',
          ),
        ),
      ).thenAnswer((_) async => true);

      when(
        () => mockPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(null);

      await service.initialize();

      expect(tz.local.name, equals('America/Argentina/Buenos_Aires'));
    });

    test('requestPermission solicita permisos en Android 13+', () async {
      when(
        () => mockPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(mockAndroidPlugin);

      when(() => mockAndroidPlugin.requestNotificationsPermission())
          .thenAnswer((_) async => true);

      final result = await service.requestPermission();

      expect(result, isTrue);
      verify(() => mockAndroidPlugin.requestNotificationsPermission())
          .called(1);
    });

    test(
      'requestPermission solicita permisos en iOS cuando no es Android',
      () async {
        when(
          () => mockPlugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >(),
        ).thenReturn(null);

        when(
          () => mockPlugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >(),
        ).thenReturn(mockIosPlugin);

        when(
          () => mockIosPlugin.requestPermissions(
            alert: any(named: 'alert'),
            badge: any(named: 'badge'),
            sound: any(named: 'sound'),
          ),
        ).thenAnswer((_) async => true);

        final result = await service.requestPermission();

        expect(result, isTrue);
        verify(
          () => mockIosPlugin.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ),
        ).called(1);
      },
    );

    test('isAllowed consulta areNotificationsEnabled en Android', () async {
      when(
        () => mockPlugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >(),
      ).thenReturn(mockAndroidPlugin);

      when(() => mockAndroidPlugin.areNotificationsEnabled())
          .thenAnswer((_) async => true);

      final result = await service.isAllowed();

      expect(result, isTrue);
      verify(() => mockAndroidPlugin.areNotificationsEnabled()).called(1);
    });

    test('scheduleAppointmentReminder rechaza fechas pasadas sin interactuar con el plugin', () async {
      final pastDate = DateTime.now().subtract(const Duration(hours: 1));

      final result = await service.scheduleAppointmentReminder(
        id: 101,
        title: 'Turno Recordatorio',
        body: 'Cita en 24hs',
        scheduledDate: pastDate,
      );

      expect(result, isFalse);
      verifyNever(
        () => mockPlugin.zonedSchedule(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
        ),
      );
    });

    test('scheduleAppointmentReminder programa la notificacion para fechas futuras usando zonedSchedule', () async {
      final futureDate = DateTime.now().add(const Duration(hours: 24));

      when(
        () => mockPlugin.zonedSchedule(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: any(named: 'androidScheduleMode'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});

      final result = await service.scheduleAppointmentReminder(
        id: 101,
        title: 'Turno Recordatorio',
        body: 'Cita en 24hs',
        scheduledDate: futureDate,
        payload: 'turno_101',
      );

      expect(result, isTrue);
      verify(
        () => mockPlugin.zonedSchedule(
          id: 101,
          title: 'Turno Recordatorio',
          body: 'Cita en 24hs',
          scheduledDate: any(named: 'scheduledDate'),
          notificationDetails: any(named: 'notificationDetails'),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          payload: 'turno_101',
        ),
      ).called(1);
    });

    test('showNotification despliega notificacion inmediata con el canal seleccionado', () async {
      when(
        () => mockPlugin.show(
          id: any(named: 'id'),
          title: any(named: 'title'),
          body: any(named: 'body'),
          notificationDetails: any(named: 'notificationDetails'),
          payload: any(named: 'payload'),
        ),
      ).thenAnswer((_) async {});

      await service.showNotification(
        id: 202,
        title: 'Llamado a consultorio',
        body: 'El Dr. Gómez lo espera en Consultorio 304',
        channelId: LocalNotificationService.appointmentCallsChannel.id,
        payload: 'turno_101',
      );

      verify(
        () => mockPlugin.show(
          id: 202,
          title: 'Llamado a consultorio',
          body: 'El Dr. Gómez lo espera en Consultorio 304',
          notificationDetails: any(named: 'notificationDetails'),
          payload: 'turno_101',
        ),
      ).called(1);
    });

    test(
      'cancelNotification invoca cancel con el id correspondiente',
      () async {
        when(() => mockPlugin.cancel(id: 101)).thenAnswer((_) async {});

        await service.cancelNotification(101);

        verify(() => mockPlugin.cancel(id: 101)).called(1);
      },
    );

    test('cancelAllNotifications invoca cancelAll en el plugin', () async {
      when(() => mockPlugin.cancelAll()).thenAnswer((_) async {});

      await service.cancelAllNotifications();

      verify(() => mockPlugin.cancelAll()).called(1);
    });

    test(
      'getNotificationAppLaunchDetails consulta launch details al plugin',
      () async {
        when(() => mockPlugin.getNotificationAppLaunchDetails())
            .thenAnswer((_) async => const NotificationAppLaunchDetails(false));

        final details = await service.getNotificationAppLaunchDetails();

        expect(details?.didNotificationLaunchApp, isFalse);
        verify(() => mockPlugin.getNotificationAppLaunchDetails()).called(1);
      },
    );
  });
}
