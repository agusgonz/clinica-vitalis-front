import 'dart:io';

import 'package:clinica_vitalis_app/core/services/crypto_isolate_service.dart';
import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/local/appointments_dao.dart';
import 'package:clinica_vitalis_app/data/local/clinical_drafts_dao.dart';
import 'package:clinica_vitalis_app/data/local/database_helper.dart';
import 'package:clinica_vitalis_app/data/local/medical_documents_dao.dart';
import 'package:clinica_vitalis_app/data/local/notifications_dao.dart';
import 'package:clinica_vitalis_app/data/repositories/appointment_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/medical_history_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/notification_repository.dart';
import 'package:clinica_vitalis_app/data/services/clinical_encounter_service.dart';
import 'package:clinica_vitalis_app/data/services/preferences_service.dart';
import 'package:clinica_vitalis_app/domain/models/clinical_encounter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/mocks.dart';

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

class _MockClinicalEncounterService extends Mock
    implements ClinicalEncounterService {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('Persistencia local cifrada, reinicio simulado y purga en logout', () {
    late Directory tempDir;
    late String dbPath;
    late Map<String, String> secureStoreMap;
    late _MockSecureStorage mockSecureStorage;
    late InMemorySharedPreferencesAsync inMemoryPrefs;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('vitalis_persist_test_');
      dbPath = p.join(tempDir.path, 'vitalis_restart_test.db');

      secureStoreMap = <String, String>{};
      mockSecureStorage = _MockSecureStorage();

      when(
        () => mockSecureStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((invocation) async {
        secureStoreMap[invocation.namedArguments[#key] as String] =
            invocation.namedArguments[#value] as String;
      });
      when(() => mockSecureStorage.read(key: any(named: 'key')))
          .thenAnswer((invocation) async {
            return secureStoreMap[invocation.namedArguments[#key] as String];
          });
      when(() => mockSecureStorage.delete(key: any(named: 'key')))
          .thenAnswer((invocation) async {
            secureStoreMap.remove(invocation.namedArguments[#key] as String);
          });
      when(() => mockSecureStorage.deleteAll()).thenAnswer((_) async {
        secureStoreMap.clear();
      });
      when(() => mockSecureStorage.readAll())
          .thenAnswer((_) async => Map<String, String>.from(secureStoreMap));

      inMemoryPrefs = InMemorySharedPreferencesAsync.withData({
        'external_sdk_key': 'preserve-me',
      });
      SharedPreferencesAsyncPlatform.instance = inMemoryPrefs;
    });

    tearDown(() {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    });

    test('cifra datos clínicos en SQLite, sobrevive a un reinicio simulado offline y purga en logout', () async {
      final fixedClock = FixedClock(DateTime(2026, 11, 20, 11, 30));
      final cryptoService = CryptoIsolateService(
        secureStorage: mockSecureStorage,
      );

      // --- SESSION 1: ONLINE FETCH & SAVE DRAFT ---
      final helper1 = DatabaseHelper(
        factory: databaseFactoryFfi,
        databaseName: dbPath,
        singleInstance: false,
        isWebOverride: false,
      );
      final apptsDao1 = AppointmentsDao(helper1);
      final docsDao1 = MedicalDocumentsDao(helper1);
      final draftsDao1 = ClinicalDraftsDao(helper1);
      final notifsDao1 = NotificationsDao(helper1);
      final prefs1 = PreferencesService();

      final apptService1 = MockAppointmentService();
      final historyService1 = MockMedicalHistoryService();
      final encounterService1 = _MockClinicalEncounterService();
      final notifService1 = MockNotificationService();

      when(() => apptService1.getScheduledAppointments()).thenAnswer(
        (_) async => [
          {
            'id': 'turno_77',
            'patient_id': 'pac_1',
            'doctor': {
              'id': 'doc_1',
              'name': 'Dr. Gregory House',
              'specialty': 'Diagnóstico',
              'branch': 'Central',
              'photo_url': 'https://example.com/house.jpg',
            },
            'date_time': '28/11/2026 - 10:00 hs',
            'office': 'Consultorio 4',
            'branch': 'Central',
            'status': 'booked',
            'is_upcoming': true,
          },
        ],
      );
      when(() => historyService1.getRecords()).thenAnswer(
        (_) async => [
          {
            'id': 'rx_55',
            'title': 'Amoxicilina 500mg',
            'subtitle': 'Dr. Gregory House',
            'type': 'prescription',
            'date': '20/11/2026',
            'button_label': 'Ver Receta',
          },
        ],
      );
      when(() => notifService1.getNotifications()).thenAnswer(
        (_) async => [
          {
            'id': 'notif_99',
            'title': 'Recordatorio de turno',
            'message': 'Control el 28/11',
            'date': 'Hoy',
            'is_read': false,
            'type': 'appointmentReminder',
          },
        ],
      );

      final apptRepo1 = AppointmentRepository(
        service: apptService1,
        appointmentsDao: apptsDao1,
        cryptoService: cryptoService,
        preferencesService: prefs1,
        clock: fixedClock,
      );
      final historyRepo1 = MedicalHistoryRepository(
        service: historyService1,
        medicalDocumentsDao: docsDao1,
        cryptoService: cryptoService,
        preferencesService: prefs1,
        clock: fixedClock,
      );
      final encounterRepo1 = ClinicalEncounterRepository(
        service: encounterService1,
        clinicalDraftsDao: draftsDao1,
        cryptoService: cryptoService,
        clock: fixedClock,
      );
      final notifRepo1 = NotificationRepository(
        service: notifService1,
        notificationsDao: notifsDao1,
        clock: fixedClock,
      );

      await apptRepo1.getScheduledAppointments();
      await historyRepo1.getRecords();
      await notifRepo1.getNotifications();
      await encounterRepo1.saveDraft(
        ClinicalEncounterDraft(
          appointmentId: 'turno_77',
          patientId: 'pac_1',
          reason: 'Dolor abdominal agudo',
          vitals: const FormVitals(
            systolicPressure: 125,
            diastolicPressure: 82,
            weight: 74.5,
            temperature: 37.8,
          ),
          soap: const FormSoap(
            subjective: 'Paciente refiere dolor en epigastrio.',
            objective: 'Abdomen blando depresible.',
            assessment: 'Gastritis aguda probable.',
            plan: 'Omeprazol 20mg VO.',
          ),
          updatedAt: fixedClock.now(),
        ),
      );
      await prefs1.setLastLoginEmail('paciente@vitalis.com');

      // Verify sensitive clinical payloads are AES-256 encrypted at rest.
      final storedDraftRow = await draftsDao1.getByKey('encounter_turno_77');
      expect(storedDraftRow, isNotNull);
      expect(storedDraftRow!.encryptedPayload, isNot(contains('Gastritis')));
      expect(storedDraftRow.encryptedPayload, isNot(contains('Omeprazol')));

      final storedDocRow = await docsDao1.getById('rx_55');
      expect(storedDocRow, isNotNull);
      expect(storedDocRow!.encryptedPayload, isNot(contains('Amoxicilina')));

      // Simulate app process termination: close SQLite handle & discard repos.
      await helper1.close();

      // --- SESSION 2: SIMULATED RESTART (OFFLINE NETWORK) ---
      final helper2 = DatabaseHelper(
        factory: databaseFactoryFfi,
        databaseName: dbPath,
        singleInstance: false,
        isWebOverride: false,
      );
      final apptsDao2 = AppointmentsDao(helper2);
      final docsDao2 = MedicalDocumentsDao(helper2);
      final draftsDao2 = ClinicalDraftsDao(helper2);
      final notifsDao2 = NotificationsDao(helper2);
      final prefs2 = PreferencesService();

      final apptServiceOffline = MockAppointmentService();
      final historyServiceOffline = MockMedicalHistoryService();
      final encounterServiceOffline = _MockClinicalEncounterService();
      final notifServiceOffline = MockNotificationService();

      when(() => apptServiceOffline.getScheduledAppointments())
          .thenThrow(Exception('Offline'));
      when(() => historyServiceOffline.getRecords())
          .thenThrow(Exception('Offline'));
      when(() => notifServiceOffline.getNotifications())
          .thenThrow(Exception('Offline'));

      final apptRepo2 = AppointmentRepository(
        service: apptServiceOffline,
        appointmentsDao: apptsDao2,
        cryptoService: cryptoService,
        preferencesService: prefs2,
      );
      final historyRepo2 = MedicalHistoryRepository(
        service: historyServiceOffline,
        medicalDocumentsDao: docsDao2,
        cryptoService: cryptoService,
        preferencesService: prefs2,
      );
      final encounterRepo2 = ClinicalEncounterRepository(
        service: encounterServiceOffline,
        clinicalDraftsDao: draftsDao2,
        cryptoService: cryptoService,
      );
      final notifRepo2 = NotificationRepository(
        service: notifServiceOffline,
        notificationsDao: notifsDao2,
      );

      final offlineAppts = await apptRepo2.getScheduledAppointments();
      expect(offlineAppts, hasLength(1));
      expect(offlineAppts.first.id, equals('turno_77'));
      expect(offlineAppts.first.doctor.name, equals('Dr. Gregory House'));

      final offlineDocs = await historyRepo2.getRecords();
      expect(offlineDocs, hasLength(1));
      expect(offlineDocs.first.title, equals('Amoxicilina 500mg'));

      final restoredDraft = await encounterRepo2.loadDraft('turno_77');
      expect(restoredDraft, isNotNull);
      expect(restoredDraft!.soap.plan, equals('Omeprazol 20mg VO.'));

      final offlineNotifs = await notifRepo2.getNotifications();
      expect(offlineNotifs, hasLength(1));
      expect(offlineNotifs.first.id, equals('notif_99'));

      expect(await apptRepo2.getLastSyncTime(), equals(fixedClock.now()));
      expect(await historyRepo2.getLastSyncTime(), equals(fixedClock.now()));
      expect(await prefs2.getLastLoginEmail(), equals('paciente@vitalis.com'));

      // --- LOGOUT PURGE ---
      await apptRepo2.clearAllStorage();
      await historyRepo2.clearAllStorage();
      await encounterRepo2.clearAllStorage();
      await notifRepo2.clearAllStorage();
      await helper2.clearAllTables();
      await prefs2.clear();
      await mockSecureStorage.deleteAll();

      expect(await apptsDao2.getAll(), isEmpty);
      expect(await docsDao2.getAll(), isEmpty);
      expect(await draftsDao2.getAll(), isEmpty);
      expect(await notifsDao2.getAll(), isEmpty);
      expect(await prefs2.getLastLoginEmail(), equals(''));
      expect(await prefs2.getLastSyncAppointments(), isNull);
      expect(await prefs2.getLastSyncHistory(), isNull);
      expect(secureStoreMap, isEmpty);

      // Third-party keys must remain intact thanks to allowList clearing.
      final externalPrefs = SharedPreferencesAsync();
      expect(
        await externalPrefs.getString('external_sdk_key'),
        equals('preserve-me'),
      );

      await helper2.close();
    });
  });
}
