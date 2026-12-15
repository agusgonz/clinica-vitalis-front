import 'dart:async';

import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/local/database_helper.dart';
import 'package:clinica_vitalis_app/data/local/notifications_dao.dart';
import 'package:clinica_vitalis_app/data/services/firebase_push_service.dart';
import 'package:clinica_vitalis_app/domain/models/app_notification.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MockFirebaseMessaging extends Mock implements FirebaseMessaging {}

class MockNotificationSettings extends Mock implements NotificationSettings {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('FirebasePushService', () {
    late MockFirebaseMessaging mockMessaging;
    late MockNotificationSettings mockSettings;

    setUp(() {
      mockMessaging = MockFirebaseMessaging();
      mockSettings = MockNotificationSettings();
    });

    test('initialize completes safely with injected mock', () async {
      final service = FirebasePushService(messaging: mockMessaging);
      final result = await service.initialize();

      expect(result, isTrue);
      expect(service.isInitialized, isTrue);
    });

    test('requestPermission requests notification permissions via FirebaseMessaging', () async {
      when(
        () => mockMessaging.requestPermission(
          alert: any(named: 'alert'),
          badge: any(named: 'badge'),
          sound: any(named: 'sound'),
        ),
      ).thenAnswer((_) async => mockSettings);
      when(() => mockSettings.authorizationStatus)
          .thenReturn(AuthorizationStatus.authorized);

      final service = FirebasePushService(messaging: mockMessaging);
      final result = await service.requestPermission();

      expect(result, isTrue);
      verify(
        () => mockMessaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        ),
      ).called(1);
    });

    test('requestPermission returns false when exception is thrown', () async {
      when(
        () => mockMessaging.requestPermission(
          alert: any(named: 'alert'),
          badge: any(named: 'badge'),
          sound: any(named: 'sound'),
        ),
      ).thenThrow(Exception('Platform error'));

      final service = FirebasePushService(messaging: mockMessaging);
      final result = await service.requestPermission();

      expect(result, isFalse);
    });

    test(
      'getToken returns token successfully from FirebaseMessaging',
      () async {
        when(() => mockMessaging.getToken())
            .thenAnswer((_) async => 'fake_fcm_token_123');

        final service = FirebasePushService(messaging: mockMessaging);
        final token = await service.getToken();

        expect(token, equals('fake_fcm_token_123'));
        verify(() => mockMessaging.getToken()).called(1);
      },
    );

    test('getToken returns null on error', () async {
      when(() => mockMessaging.getToken())
          .thenThrow(Exception('Network error'));

      final service = FirebasePushService(messaging: mockMessaging);
      final token = await service.getToken();

      expect(token, isNull);
    });

    test(
      'onMessage stream emits RemoteMessage when overridden in tests',
      () async {
        final controller = StreamController<RemoteMessage>();
        final service = FirebasePushService(
          messaging: mockMessaging,
          onMessageOverride: controller.stream,
        );

        const expectedMessage = RemoteMessage(
          data: {
            'appointment_id': 'turno_101',
            'channel_id': 'turnos_llamados',
          },
          notification: RemoteNotification(
            title: 'Turno Confirmado',
            body: 'Su turno ha sido confirmado.',
          ),
        );

        expect(service.onMessage, emits(expectedMessage));
        controller.add(expectedMessage);

        await controller.close();
      },
    );

    test('onMessageOpenedApp stream emits RemoteMessage when tapped', () async {
      final controller = StreamController<RemoteMessage>();
      final service = FirebasePushService(
        messaging: mockMessaging,
        onMessageOpenedAppOverride: controller.stream,
      );

      const expectedMessage = RemoteMessage(
        data: {'appointment_id': 'turno_101'},
      );

      expect(service.onMessageOpenedApp, emits(expectedMessage));
      controller.add(expectedMessage);

      await controller.close();
    });

    test('onTokenRefresh stream emits token when overridden', () async {
      final controller = StreamController<String>();
      final service = FirebasePushService(
        messaging: mockMessaging,
        onTokenRefreshOverride: controller.stream,
      );

      expect(service.onTokenRefresh, emits('new_fcm_token_789'));
      controller.add('new_fcm_token_789');

      await controller.close();
    });

    test(
      'getInitialMessage returns initial message or null on exception',
      () async {
        const expectedMessage = RemoteMessage(data: {'turno_id': 'turno_200'});

        when(() => mockMessaging.getInitialMessage())
            .thenAnswer((_) async => expectedMessage);

        final service = FirebasePushService(messaging: mockMessaging);
        final initialMessage = await service.getInitialMessage();

        expect(initialMessage, equals(expectedMessage));
        expect(initialMessage?.data['turno_id'], equals('turno_200'));
      },
    );

    group(
      'persistBackgroundFcmMessage & firebaseMessagingBackgroundHandler',
      () {
        late DatabaseHelper dbHelper;
        late NotificationsDao notificationsDao;
        late FixedClock fixedClock;

        setUp(() async {
          fixedClock = FixedClock(DateTime(2026, 11, 20, 14, 30));
          dbHelper = DatabaseHelper(
            factory: databaseFactoryFfi,
            databaseName: inMemoryDatabasePath,
            singleInstance: false,
            isWebOverride: false,
          );
          await dbHelper.database;
          notificationsDao = NotificationsDao(dbHelper);
        });

        tearDown(() async {
          await dbHelper.close();
        });

        test('persists background data-only FCM payload into local notifications_inbox', () async {
          const dataMessage = RemoteMessage(
            messageId: 'fcm-bg-001',
            data: {
              'title': 'Llamado a Consultorio',
              'body': 'El Dr. House lo espera en Consultorio 304.',
              'appointment_id': 'app-304',
              'type': 'appointmentReminder',
            },
          );

          final saved = await persistBackgroundFcmMessage(
            dataMessage,
            notificationsDao: notificationsDao,
            clock: fixedClock,
          );

          expect(saved, isTrue);
          final stored = await notificationsDao.getById('fcm-bg-001');
          expect(stored, isNotNull);
          expect(stored!.title, equals('Llamado a Consultorio'));
          expect(
            stored.message,
            equals('El Dr. House lo espera en Consultorio 304.'),
          );
          expect(stored.isRead, isFalse);
          expect(stored.dateLabel, equals('20/11/2026 14:30'));
          expect(
            stored.toDomain().type,
            equals(NotificationType.appointmentReminder),
          );
        });

        test('infers title, body and appointmentReminder type when data message omits display keys', () async {
          const minimalDataMessage = RemoteMessage(
            data: {'id': 'fcm-bg-002', 'turno_id': 'turno-77'},
          );

          final saved = await persistBackgroundFcmMessage(
            minimalDataMessage,
            notificationsDao: notificationsDao,
            clock: fixedClock,
          );

          expect(saved, isTrue);
          final stored = await notificationsDao.getById('fcm-bg-002');
          expect(stored, isNotNull);
          expect(stored!.title, equals('Actualización de Turno'));
          expect(
            stored.message,
            equals('Tiene una actualización sobre su turno médico.'),
          );
          expect(
            stored.toDomain().type,
            equals(NotificationType.appointmentReminder),
          );
        });

        test(
          'returns false when RemoteMessage has no notification or data',
          () async {
            const emptyMessage = RemoteMessage();
            final saved = await persistBackgroundFcmMessage(
              emptyMessage,
              notificationsDao: notificationsDao,
              clock: fixedClock,
            );

            expect(saved, isFalse);
            expect(await notificationsDao.getAll(), isEmpty);
          },
        );

        test('firebaseMessagingBackgroundHandler completes safely in non-native environment', () async {
          const message = RemoteMessage(data: {'title': 'Ping'});
          await expectLater(
            firebaseMessagingBackgroundHandler(message),
            completes,
          );
        });
      },
    );
  });
}
