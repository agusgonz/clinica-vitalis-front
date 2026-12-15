import 'package:clinica_vitalis_app/core/services/crypto_isolate_service.dart';
import 'package:clinica_vitalis_app/core/time/clock.dart';
import 'package:clinica_vitalis_app/data/local/clinical_drafts_dao.dart';
import 'package:clinica_vitalis_app/data/local/database_helper.dart';
import 'package:clinica_vitalis_app/data/repositories/clinical_encounter_repository.dart';
import 'package:clinica_vitalis_app/data/services/clinical_draft_storage.dart';
import 'package:clinica_vitalis_app/domain/models/clinical_encounter.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/fake_background_task_service.dart';
import '../../helpers/mocks.dart';

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('ClinicalEncounterRepository', () {
    late MockClinicalEncounterService mockService;
    late FakeBackgroundTaskService fakeBackgroundTaskService;
    late InMemoryClinicalDraftStorage inMemoryDraftStorage;
    late DatabaseHelper dbHelper;
    late ClinicalDraftsDao clinicalDraftsDao;
    late Map<String, String> secureStoreMap;
    late _MockSecureStorage mockSecureStorage;
    late CryptoIsolateService cryptoService;
    late FixedClock fixedClock;
    late ClinicalEncounterRepository repository;

    setUp(() async {
      mockService = MockClinicalEncounterService();
      fakeBackgroundTaskService = FakeBackgroundTaskService();
      inMemoryDraftStorage = InMemoryClinicalDraftStorage();
      fixedClock = FixedClock(DateTime(2026, 11, 20, 14, 0));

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

      cryptoService = CryptoIsolateService(secureStorage: mockSecureStorage);

      dbHelper = DatabaseHelper(
        factory: databaseFactoryFfi,
        databaseName: inMemoryDatabasePath,
        singleInstance: false,
        isWebOverride: false,
      );
      await dbHelper.database;
      clinicalDraftsDao = ClinicalDraftsDao(dbHelper);

      repository = ClinicalEncounterRepository(
        service: mockService,
        backgroundTaskService: fakeBackgroundTaskService,
        draftStorage: inMemoryDraftStorage,
        clinicalDraftsDao: clinicalDraftsDao,
        cryptoService: cryptoService,
        clock: fixedClock,
      );
    });

    tearDown(() async {
      await dbHelper.close();
    });

    test('fetchEncountersForPatient maps Swagger fields, sorts descending by date and caches by patient', () async {
      when(() => mockService.getEncounters(patientId: 'pac_1')).thenAnswer(
        (_) async => [
          {
            '_id': 'enc_old',
            'patientId': {'_id': 'pac_1'},
            'practitionerId': {
              '_id': 'prac_1',
              'firstName': 'René',
              'lastName': 'Favaloro',
              'specialties': ['Cardiología'],
            },
            'appointmentId': {'_id': 'appt_1', 'specialty': 'Cardiología'},
            'reasonForVisit': 'Control previo',
            'createdAt': '2026-10-01T10:00:00.000Z',
            'vitals': {
              'systolicBP': 118,
              'diastolicBP': 76,
              'weight': 70,
              'temperature': 36.4,
            },
            'soap': {
              'subjective': 'S1',
              'objective': 'O1',
              'assessment': 'A1',
              'plan': 'P1',
            },
          },
          {
            '_id': 'enc_new',
            'patientId': 'pac_1',
            'practitionerId': 'prac_2',
            'doctor_name': 'Dra. Laura Paez',
            'specialty': 'Clínica Médica',
            'appointmentId': 'appt_2',
            'reasonForVisit': 'Chequeo anual',
            'createdAt': '2026-11-15T12:30:00.000Z',
            'vitals': {
              'systolicBP': 122,
              'diastolicBP': 80,
              'weight': 71.2,
              'temperature': 36.7,
            },
            'soap': {
              'subjective': 'S2',
              'objective': 'O2',
              'assessment': 'A2',
              'plan': 'P2',
            },
          },
        ],
      );

      final encounters = await repository.fetchEncountersForPatient('pac_1');

      expect(encounters, hasLength(2));
      expect(encounters[0].id, equals('enc_new'));
      expect(encounters[0].doctorName, equals('Dra. Laura Paez'));
      expect(encounters[0].specialty, equals('Clínica Médica'));
      expect(encounters[0].vitals.weight, equals(71.2));
      expect(encounters[0].soap.plan, equals('P2'));

      expect(encounters[1].id, equals('enc_old'));
      expect(encounters[1].doctorName, equals('René Favaloro'));
      expect(encounters[1].specialty, equals('Cardiología'));
      expect(encounters[1].appointmentId, equals('appt_1'));

      expect(
        repository.getEncountersForPatient('pac_1').map((e) => e.id),
        equals(['enc_new', 'enc_old']),
      );
    });

    test('saveDraft, loadDraft and clearDraft encrypt sensitive SOAP payload in SQLite and restore after cache clear', () async {
      final draft = ClinicalEncounterDraft(
        appointmentId: 'appt_77',
        patientId: 'pac_1',
        reason: 'Cefalea intensa',
        vitals: const FormVitals(
          systolicPressure: 130,
          diastolicPressure: 85,
          weight: 68.5,
          temperature: 37.1,
        ),
        soap: const FormSoap(
          subjective: 'Dolor frontal desde ayer.',
          objective: 'Sin rigidez de nuca.',
          assessment: 'Migraña sin aura.',
          plan: 'Sumatriptán 50mg VO.',
        ),
        updatedAt: fixedClock.now(),
      );

      await repository.saveDraft(draft);

      final rawRow = await clinicalDraftsDao.getByKey('encounter_appt_77');
      expect(rawRow, isNotNull);
      expect(rawRow!.encryptedPayload, isNot(contains('Migraña')));
      expect(rawRow.encryptedPayload, isNot(contains('Sumatriptán')));

      // Clear memory cache and verify decryption from SQLite DAO.
      repository.clearCache();
      final restored = await repository.loadDraft('appt_77');
      expect(restored, isNotNull);
      expect(restored!.reason, equals('Cefalea intensa'));
      expect(restored.soap.plan, equals('Sumatriptán 50mg VO.'));
      expect(restored.vitals.systolicPressure, equals(130));

      await repository.clearDraft('appt_77');
      expect(await clinicalDraftsDao.getByKey('encounter_appt_77'), isNull);
      expect(await repository.loadDraft('appt_77'), isNull);
    });

    test('createEncounter clears pending draft and caches created encounter on success', () async {
      await clinicalDraftsDao.upsert(
        CachedClinicalDraftRecord(
          draftKey: 'pending_soap_encounter',
          appointmentId: 'appt_10',
          patientId: 'pac_1',
          systolicPressure: 120,
          diastolicPressure: 80,
          weight: 70.0,
          temperature: 36.5,
          isSynced: false,
          updatedAt: fixedClock.now(),
          encryptedPayload: 'stale_cipher',
        ),
      );
      await inMemoryDraftStorage.saveDraft('pending_soap_encounter', '{}');

      when(
        () => mockService.createEncounter(
          encounterData: any(named: 'encounterData'),
        ),
      ).thenAnswer(
        (_) async => {
          '_id': 'enc_created_1',
          'patientId': 'pac_1',
          'practitionerId': 'prac_1',
          'doctor_name': 'Dr. René Favaloro',
          'specialty': 'Cardiología',
          'appointmentId': 'appt_10',
          'reasonForVisit': 'Control',
          'createdAt': '2026-11-20T14:00:00.000Z',
          'vitals': {
            'systolicBP': 120,
            'diastolicBP': 80,
            'weight': 70.0,
            'temperature': 36.5,
          },
          'soap': {
            'subjective': 'S',
            'objective': 'O',
            'assessment': 'A',
            'plan': 'P',
          },
        },
      );

      final created = await repository.createEncounter(
        patientId: 'pac_1',
        professionalId: 'prac_1',
        doctorName: 'Dr. René Favaloro',
        specialty: 'Cardiología',
        appointmentId: 'appt_10',
        reason: 'Control',
        vitals: const FormVitals(
          systolicPressure: 120,
          diastolicPressure: 80,
          weight: 70.0,
          temperature: 36.5,
        ),
        soap: const FormSoap(
          subjective: 'S',
          objective: 'O',
          assessment: 'A',
          plan: 'P',
        ),
      );

      expect(created.id, equals('enc_created_1'));
      expect(
        await clinicalDraftsDao.getByKey('pending_soap_encounter'),
        isNull,
      );
      expect(
        await inMemoryDraftStorage.loadDraft('pending_soap_encounter'),
        isNull,
      );
      expect(repository.getEncountersForPatient('pac_1'), hasLength(1));
    });

    test('createEncounter encrypts pending draft, queues upload_soap_note task and rethrows when offline', () async {
      when(
        () => mockService.createEncounter(
          encounterData: any(named: 'encounterData'),
        ),
      ).thenThrow(Exception('Network offline'));

      await expectLater(
        () => repository.createEncounter(
          patientId: 'pac_1',
          professionalId: 'prac_1',
          doctorName: 'Dr. House',
          specialty: 'Diagnóstico',
          appointmentId: 'appt_55',
          reason: 'Fiebre persistente',
          vitals: const FormVitals(
            systolicPressure: 118,
            diastolicPressure: 75,
            weight: 74.0,
            temperature: 38.6,
          ),
          soap: const FormSoap(
            subjective: 'Fiebre 3 días.',
            objective: '38.6°C.',
            assessment: 'Síndrome febril.',
            plan: 'Paracetamol 1g.',
          ),
        ),
        throwsException,
      );

      final pendingRow = await clinicalDraftsDao.getByKey(
        'pending_soap_encounter',
      );
      expect(pendingRow, isNotNull);
      expect(pendingRow!.encryptedPayload, isNot(contains('Paracetamol')));
      expect(
        await inMemoryDraftStorage.loadDraft('pending_soap_encounter'),
        isNotNull,
      );
      expect(fakeBackgroundTaskService.oneOffTasks, hasLength(1));
      expect(
        fakeBackgroundTaskService.oneOffTasks.single['taskName'],
        equals('upload_soap_note'),
      );
      expect(
        fakeBackgroundTaskService
            .oneOffTasks
            .single['requiresNetworkConnected'],
        isTrue,
      );
    });

    test('syncPendingEncounters decrypts SQLite draft, syncs, clears storage and cancels background tasks', () async {
      // Idempotent when nothing is pending.
      expect(await repository.syncPendingEncounters(), isTrue);

      // Queue a pending encounter via failed createEncounter.
      when(
        () => mockService.createEncounter(
          encounterData: any(named: 'encounterData'),
        ),
      ).thenThrow(Exception('Offline'));

      await expectLater(
        () => repository.createEncounter(
          patientId: 'pac_9',
          professionalId: 'prac_1',
          doctorName: 'Dr. House',
          specialty: 'Diagnóstico',
          appointmentId: 'appt_99',
          reason: 'Disnea',
          vitals: const FormVitals(
            systolicPressure: 135,
            diastolicPressure: 85,
            weight: 80.0,
            temperature: 36.9,
          ),
          soap: const FormSoap(
            subjective: 'Disnea leve.',
            objective: 'SatO2 97%.',
            assessment: 'Broncoespasmo.',
            plan: 'Salbutamol inhalador.',
          ),
        ),
        throwsException,
      );

      // If sync fails again, draft is preserved.
      expect(await repository.syncPendingEncounters(), isFalse);
      expect(
        await clinicalDraftsDao.getByKey('pending_soap_encounter'),
        isNotNull,
      );

      // Network recovers: sync succeeds and avoids duplicating cache.
      when(
        () => mockService.createEncounter(
          encounterData: any(named: 'encounterData'),
        ),
      ).thenAnswer(
        (_) async => {
          '_id': 'enc_synced_99',
          'patientId': 'pac_9',
          'practitionerId': 'prac_1',
          'appointmentId': 'appt_99',
          'reasonForVisit': 'Disnea',
          'createdAt': '2026-11-20T14:15:00.000Z',
          'vitals': {
            'systolicBP': 135,
            'diastolicBP': 85,
            'weight': 80.0,
            'temperature': 36.9,
          },
          'soap': {
            'subjective': 'Disnea leve.',
            'objective': 'SatO2 97%.',
            'assessment': 'Broncoespasmo.',
            'plan': 'Salbutamol inhalador.',
          },
        },
      );

      expect(await repository.syncPendingEncounters(), isTrue);
      expect(
        await clinicalDraftsDao.getByKey('pending_soap_encounter'),
        isNull,
      );
      expect(
        await inMemoryDraftStorage.loadDraft('pending_soap_encounter'),
        isNull,
      );
      expect(fakeBackgroundTaskService.allTasksCancelled, isTrue);
      expect(repository.getEncountersForPatient('pac_9'), hasLength(1));
    });

    test(
      'clearAllStorage clears in-memory cache, SQLite drafts and draft storage',
      () async {
        await repository.saveDraft(
          ClinicalEncounterDraft(
            appointmentId: 'appt_clean',
            patientId: 'pac_1',
            reason: 'Control',
            vitals: const FormVitals(
              systolicPressure: 120,
              diastolicPressure: 80,
              weight: 70,
              temperature: 36.5,
            ),
            soap: const FormSoap(
              subjective: 'S',
              objective: 'O',
              assessment: 'A',
              plan: 'P',
            ),
            updatedAt: fixedClock.now(),
          ),
        );

        await repository.clearAllStorage();

        expect(await clinicalDraftsDao.getAll(), isEmpty);
        expect(
          await inMemoryDraftStorage.loadDraft('encounter_appt_clean'),
          isNull,
        );
        expect(await repository.loadDraft('appt_clean'), isNull);
      },
    );
  });
}
