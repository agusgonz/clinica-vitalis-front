import 'package:clinica_vitalis_app/core/services/crypto_isolate_service.dart';
import 'package:clinica_vitalis_app/data/local/database_helper.dart';
import 'package:clinica_vitalis_app/data/local/medical_documents_dao.dart';
import 'package:clinica_vitalis_app/data/repositories/medical_history_repository.dart';
import 'package:clinica_vitalis_app/data/services/patient_encrypted_storage.dart';
import 'package:clinica_vitalis_app/domain/models/medical_document.dart';
import 'package:clinica_vitalis_app/domain/models/patient_medical_history.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../../helpers/mocks.dart';

class _MockSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
  });

  group('MedicalHistoryRepository', () {
    late MockMedicalHistoryService mockService;
    late MedicalHistoryRepository repository;

    final rawRecords = [
      {
        'id': 'hist_1',
        'title': 'Informe Consulta',
        'subtitle': 'Dra. Paez',
        'type': 'report',
        'date': '10/07/2026',
        'button_label': 'Ver',
      },
      {
        'id': 'hist_2',
        'title': 'Laboratorio',
        'subtitle': 'Lab Central',
        'type': 'labTest',
        'date': '14/08/2026',
        'button_label': 'PDF',
      },
      {
        'id': 'hist_3',
        'title': 'Receta',
        'subtitle': 'Enalapril',
        'type': 'prescription',
        'date': '20/08/2026',
        'button_label': 'QR',
      },
      {
        'id': 'hist_4',
        'title': 'Otro Documento',
        'subtitle': 'Tipo desconocido',
        'type': 'unknown_type',
        'date': '21/08/2026',
        'button_label': 'Ver',
      },
    ];

    setUp(() {
      mockService = MockMedicalHistoryService();
      repository = MedicalHistoryRepository(service: mockService);
    });

    test('mapea correctamente report, labTest, prescription y fallback a DocumentType.report', () async {
      when(() => mockService.getRecords()).thenAnswer((_) async => rawRecords);

      final records = await repository.getRecords();

      expect(records, hasLength(4));
      expect(records[0].type, equals(DocumentType.report));
      expect(records[0].buttonLabel, equals('Ver'));
      expect(records[1].type, equals(DocumentType.labTest));
      expect(records[1].buttonLabel, equals('PDF'));
      expect(records[2].type, equals(DocumentType.prescription));
      expect(records[2].buttonLabel, equals('QR'));
      expect(records[3].type, equals(DocumentType.report));
    });

    test('utiliza la caché en llamadas subsecuentes sin volver a invocar el servicio', () async {
      when(() => mockService.getRecords()).thenAnswer((_) async => rawRecords);

      final first = await repository.getRecords();
      final second = await repository.getRecords();

      expect(identical(first, second), isTrue);
      verify(() => mockService.getRecords()).called(1);
    });

    test('propaga excepciones del servicio', () async {
      when(() => mockService.getRecords())
          .thenThrow(Exception('Fallo en servidor'));

      expect(() => repository.getRecords(), throwsException);
    });

    test('getLatestEncounter mapea correctamente signos vitales y notas SOAP a ClinicalEncounter', () async {
      when(() => mockService.getLatestEncounter()).thenAnswer(
        (_) async => {
          'id': 'enc_001',
          'appointment_id': 'turno_100',
          'doctor_name': 'Dra. Laura Paez',
          'specialty': 'Medicina General',
          'reason': 'Control de rutina',
          'date': '2026-07-10T10:30:00.000Z',
          'vitals': {
            'systolic_pressure': 120,
            'diastolic_pressure': 80,
            'weight': 68.5,
            'temperature': 36.5,
          },
          'soap': {
            'subjective': 'Paciente asintomática.',
            'objective': 'Normotensa.',
            'assessment': 'Hipertensión controlada.',
            'plan': 'Continuar medicación.',
          },
        },
      );

      final encounter = await repository.getLatestEncounter();

      expect(encounter, isNotNull);
      expect(encounter!.id, equals('enc_001'));
      expect(encounter.vitals.systolicPressure, equals(120));
      expect(encounter.vitals.diastolicPressure, equals(80));
      expect(encounter.vitals.weight, equals(68.5));
      expect(encounter.vitals.temperature, equals(36.5));
      expect(encounter.soap.assessment, equals('Hipertensión controlada.'));

      // Verify cache
      final cached = await repository.getLatestEncounter();
      expect(identical(encounter, cached), isTrue);
      verify(() => mockService.getLatestEncounter()).called(1);
    });

    test(
      'getLatestEncounter retorna null si el servicio retorna null',
      () async {
        when(() => mockService.getLatestEncounter())
            .thenAnswer((_) async => null);

        final encounter = await repository.getLatestEncounter();

        expect(encounter, isNull);
      },
    );

    test('maps Spanish backend encuentros and recetas into MedicalDocument and ClinicalEncounter', () async {
      when(() => mockService.getRecords()).thenAnswer(
        (_) async => [
          {
            'record_type': 'encuentro',
            '_id': 'enc_es_1',
            'motivoConsulta': 'Control cardiológico',
            'fecha': '2026-08-15T10:30:00.000Z',
            'profesionalId': {
              '_id': 'prof_1',
              'nombre': 'René',
              'apellido': 'Favaloro',
              'especialidades': ['Cardiología'],
            },
          },
          {
            'record_type': 'receta',
            'encuentroId': 'enc_es_1',
            'fecha': '2026-08-15T10:30:00.000Z',
            'profesional': 'René Favaloro',
            'motivoConsulta': 'Control cardiológico',
            'indicacionesPlan': 'Aspirina 100mg diaria',
          },
        ],
      );

      when(() => mockService.getLatestEncounter()).thenAnswer(
        (_) async => {
          '_id': 'enc_es_1',
          'citaId': {'_id': 'cita_1', 'especialidad': 'Cardiología'},
          'profesionalId': {
            '_id': 'prof_1',
            'nombre': 'René',
            'apellido': 'Favaloro',
            'especialidades': ['Cardiología'],
          },
          'motivoConsulta': 'Control cardiológico',
          'fecha': '2026-08-15T10:30:00.000Z',
          'vitals': {
            'presionSistolica': 118,
            'presionDiastolica': 76,
            'peso': 72.0,
            'temperatura': 36.4,
          },
          'soap': {
            'subjetivo': 'Sin síntomas.',
            'objetivo': 'Ritmo regular.',
            'apreciacion': 'Evolución favorable.',
            'plan': 'Aspirina 100mg diaria',
          },
        },
      );

      final docs = await repository.getRecords();
      expect(docs, hasLength(2));
      expect(docs[0].type, equals(DocumentType.report));
      expect(docs[0].title, equals('Control cardiológico'));
      expect(docs[0].subtitle, contains('René Favaloro'));
      expect(docs[0].date, equals('15/08/2026'));
      expect(docs[1].type, equals(DocumentType.prescription));
      expect(docs[1].title, equals('Receta: Control cardiológico'));
      expect(docs[1].subtitle, contains('Aspirina 100mg diaria'));
      expect(docs[1].buttonLabel, equals('Ver'));

      final encounter = await repository.getLatestEncounter();
      expect(encounter, isNotNull);
      expect(encounter!.id, equals('enc_es_1'));
      expect(encounter.appointmentId, equals('cita_1'));
      expect(encounter.doctorName, equals('René Favaloro'));
      expect(encounter.specialty, equals('Cardiología'));
      expect(encounter.vitals.systolicPressure, equals(118));
      expect(encounter.vitals.diastolicPressure, equals(76));
      expect(encounter.soap.subjective, equals('Sin síntomas.'));
      expect(encounter.soap.plan, equals('Aspirina 100mg diaria'));

      repository.clearCache();
      await repository.getLatestEncounter();
      verify(() => mockService.getLatestEncounter()).called(2);
    });

    test('maps English backend encounters and prescriptions into MedicalDocument and ClinicalEncounter', () async {
      when(() => mockService.getRecords()).thenAnswer(
        (_) async => [
          {
            'record_type': 'encounter',
            '_id': 'enc_en_1',
            'reasonForVisit': 'Chequeo cardiológico',
            'date': '2026-09-20T10:30:00.000Z',
            'practitionerId': {
              '_id': 'prac_1',
              'firstName': 'René',
              'lastName': 'Favaloro',
              'specialties': ['Cardiología'],
            },
          },
          {
            'record_type': 'prescription',
            'encounterId': 'enc_en_1',
            'date': '2026-09-20T10:30:00.000Z',
            'practitioner': 'René Favaloro',
            'reasonForVisit': 'Chequeo cardiológico',
            'planInstructions': 'Losartan 50mg diaria',
          },
        ],
      );

      when(() => mockService.getLatestEncounter()).thenAnswer(
        (_) async => {
          '_id': 'enc_en_1',
          'appointmentId': {'_id': 'appt_1', 'specialty': 'Cardiología'},
          'practitionerId': {
            '_id': 'prac_1',
            'firstName': 'René',
            'lastName': 'Favaloro',
            'specialties': ['Cardiología'],
          },
          'reasonForVisit': 'Chequeo cardiológico',
          'date': '2026-09-20T10:30:00.000Z',
          'vitals': {
            'systolicBP': 122,
            'diastolicBP': 78,
            'weight': 71.5,
            'temperature': 36.6,
          },
          'soap': {
            'subjective': 'Buen estado general.',
            'objective': 'PA 122/78.',
            'assessment': 'Estable.',
            'plan': 'Losartan 50mg diaria',
          },
        },
      );

      final docs = await repository.getRecords();
      expect(docs, hasLength(2));
      expect(docs[0].type, equals(DocumentType.report));
      expect(docs[0].title, equals('Chequeo cardiológico'));
      expect(docs[0].subtitle, contains('René Favaloro'));
      expect(docs[0].date, equals('20/09/2026'));
      expect(docs[1].type, equals(DocumentType.prescription));
      expect(docs[1].title, equals('Receta: Chequeo cardiológico'));
      expect(docs[1].subtitle, contains('Losartan 50mg diaria'));
      expect(docs[1].buttonLabel, equals('Ver'));

      final encounter = await repository.getLatestEncounter();
      expect(encounter, isNotNull);
      expect(encounter!.id, equals('enc_en_1'));
      expect(encounter.appointmentId, equals('appt_1'));
      expect(encounter.doctorName, equals('René Favaloro'));
      expect(encounter.specialty, equals('Cardiología'));
      expect(encounter.vitals.systolicPressure, equals(122));
      expect(encounter.vitals.diastolicPressure, equals(78));
      expect(encounter.soap.subjective, equals('Buen estado general.'));
      expect(encounter.soap.plan, equals('Losartan 50mg diaria'));
    });

    test('getLatestEncounter sirve desde la caché en memoria cuando falla el servicio', () async {
      when(() => mockService.getLatestEncounter()).thenAnswer(
        (_) async => {
          'id': 'enc_001',
          'appointment_id': 'turno_100',
          'doctor_name': 'Dra. Laura Paez',
          'specialty': 'Medicina General',
          'reason': 'Control de rutina',
          'date': '2026-07-10T10:30:00.000Z',
          'vitals': {
            'systolic_pressure': 120,
            'diastolic_pressure': 80,
            'weight': 68.5,
            'temperature': 36.5,
          },
          'soap': {
            'subjective': 'Paciente asintomática.',
            'objective': 'Normotensa.',
            'assessment': 'Hipertensión controlada.',
            'plan': 'Continuar medicación.',
          },
        },
      );

      final encounter = await repository.getLatestEncounter();
      expect(encounter, isNotNull);

      when(() => mockService.getLatestEncounter())
          .thenThrow(Exception('Error de red'));

      final offlineEncounter = await repository.getLatestEncounter(
        forceRefresh: true,
      );
      expect(offlineEncounter, isNotNull);
      expect(offlineEncounter!.id, equals('enc_001'));
    });

    group('Almacenamiento Local Cifrado (AES-256) y Recetas - T003', () {
      test('persiste recetas/documentos en PatientEncryptedStorage al consultar la API', () async {
        final storage = InMemoryPatientEncryptedStorage();
        final repoWithStorage = MedicalHistoryRepository(
          service: mockService,
          encryptedStorage: storage,
        );

        when(() => mockService.getRecords())
            .thenAnswer((_) async => rawRecords);

        final records = await repoWithStorage.getRecords();
        expect(records, hasLength(4));

        final stored = await storage.loadPrescriptions();
        expect(stored, isNotNull);
        expect(stored, hasLength(4));
        expect(stored!.first.id, equals('hist_1'));
        expect(await repoWithStorage.getLastSyncTime(), isNotNull);
      });

      test(
        'getPrescriptions filtra exclusivamente documentos de tipo receta',
        () async {
          when(() => mockService.getRecords())
              .thenAnswer((_) async => rawRecords);

          final prescriptions = await repository.getPrescriptions();
          expect(prescriptions, hasLength(1));
          expect(prescriptions.first.id, equals('hist_3'));
          expect(prescriptions.first.type, equals(DocumentType.prescription));
          expect(prescriptions.first.title, equals('Receta'));
        },
      );

      test(
        'sirve recetas desde PatientEncryptedStorage cuando falla la red',
        () async {
          final storage = InMemoryPatientEncryptedStorage();
          final repoWithStorage = MedicalHistoryRepository(
            service: mockService,
            encryptedStorage: storage,
          );

          when(() => mockService.getRecords())
              .thenAnswer((_) async => rawRecords);
          await repoWithStorage.getRecords();
          repoWithStorage.clearCache();

          when(() => mockService.getRecords())
              .thenThrow(Exception('Sin conexión de red'));

          final offlineRecords = await repoWithStorage.getRecords(
            forceRefresh: true,
          );
          expect(offlineRecords, hasLength(4));

          final offlinePrescriptions = await repoWithStorage.getPrescriptions(
            forceRefresh: true,
          );
          expect(offlinePrescriptions, hasLength(1));
          expect(offlinePrescriptions.first.id, equals('hist_3'));
        },
      );

      test('clearAllStorage purga memoria y recetas cifradas', () async {
        final storage = InMemoryPatientEncryptedStorage();
        final repoWithStorage = MedicalHistoryRepository(
          service: mockService,
          encryptedStorage: storage,
        );

        when(() => mockService.getRecords())
            .thenAnswer((_) async => rawRecords);
        await repoWithStorage.getRecords();

        expect(await storage.loadPrescriptions(), isNotNull);
        await repoWithStorage.clearAllStorage();

        expect(await storage.loadPrescriptions(), isNull);
      });
    });

    group('Historia Clínica Estructurada (getMedicalHistory)', () {
      test('mapea encounters, medicalProblems y prescriptions ordenados por fecha y detecta ausencia de vitals/SOAP', () async {
        when(() => mockService.getMedicalHistory()).thenAnswer(
          (_) async => {
            'encounters': [
              {
                '_id': 'enc_older',
                'reasonForVisit': 'Consulta inicial sin signos',
                'date': '2026-06-01T09:00:00.000Z',
                'practitionerId': {
                  '_id': 'doc_1',
                  'firstName': 'Roberto',
                  'lastName': 'Gómez',
                  'specialties': ['Cardiología'],
                },
              },
              {
                '_id': 'enc_newer',
                'reasonForVisit': 'Control hipertensión',
                'date': '2026-08-15T10:30:00.000Z',
                'practitionerId': {
                  '_id': 'doc_2',
                  'firstName': 'Laura',
                  'lastName': 'Paez',
                  'specialties': ['Medicina General'],
                },
                'vitals': {
                  'systolicBP': 120,
                  'diastolicBP': 80,
                  'weight': 68.5,
                  'temperature': 36.5,
                },
                'soap': {
                  'subjective': 'Buen estado.',
                  'objective': 'PA normal.',
                  'assessment': 'Compensada.',
                  'plan': 'Enalapril 10mg.',
                },
              },
            ],
            'medicalProblems': [
              {
                '_id': 'prob_1',
                'patientId': 'pac_1',
                'title': 'Hipertensión Arterial',
                'category': 'chronic',
                'diagnosisDate': '2024-05-10T00:00:00.000Z',
                'isActive': true,
                'encounterId': 'enc_newer',
              },
            ],
            'prescriptions': [
              {
                'encounterId': 'enc_newer',
                'date': '2026-08-15T10:30:00.000Z',
                'practitioner': 'Laura Paez',
                'reasonForVisit': 'Control hipertensión',
                'planInstructions': 'Enalapril 10mg.',
              },
            ],
          },
        );

        final history = await repository.getMedicalHistory();

        expect(history.encounters, hasLength(2));
        expect(history.encounters[0].id, equals('enc_newer'));
        expect(history.encounters[0].hasVitals, isTrue);
        expect(history.encounters[0].hasSoap, isTrue);
        expect(history.encounters[1].id, equals('enc_older'));
        expect(history.encounters[1].hasVitals, isFalse);
        expect(history.encounters[1].hasSoap, isFalse);

        expect(history.medicalProblems, hasLength(1));
        expect(
          history.medicalProblems.first.title,
          equals('Hipertensión Arterial'),
        );

        expect(history.prescriptions, hasLength(1));
        expect(
          history.prescriptions.first.planInstructions,
          equals('Enalapril 10mg.'),
        );

        // Uses memory cache on subsequent calls
        final cached = await repository.getMedicalHistory();
        expect(identical(history, cached), isTrue);
        verify(() => mockService.getMedicalHistory()).called(1);
      });

      test('persiste snapshot cifrado AES-256 de PatientMedicalHistory y lo recupera offline desde SQLite', () async {
        final roundTrip = PatientMedicalHistory.fromJson(
          TestFixtures.medicalHistory.toJson(),
        );
        expect(roundTrip, equals(TestFixtures.medicalHistory));

        final secureMap = <String, String>{};
        final secureStorage = _MockSecureStorage();
        when(() => secureStorage.read(key: any(named: 'key'))).thenAnswer(
          (inv) async => secureMap[inv.namedArguments[#key] as String],
        );
        when(
          () => secureStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((inv) async {
          secureMap[inv.namedArguments[#key] as String] =
              inv.namedArguments[#value] as String;
        });

        final dbHelper = DatabaseHelper(
          factory: databaseFactoryFfi,
          databaseName: inMemoryDatabasePath,
          singleInstance: false,
          isWebOverride: false,
        );
        addTearDown(dbHelper.close);
        await dbHelper.database;
        final dao = MedicalDocumentsDao(dbHelper);
        final crypto = CryptoIsolateService(secureStorage: secureStorage);

        final repo = MedicalHistoryRepository(
          service: mockService,
          medicalDocumentsDao: dao,
          cryptoService: crypto,
        );

        when(() => mockService.getMedicalHistory()).thenAnswer(
          (_) async => {
            'encounters': [
              {
                '_id': 'enc_001',
                'reasonForVisit': 'Control anual',
                'date': '2026-07-10T10:30:00.000Z',
                'practitionerId': {
                  '_id': 'doc_2',
                  'firstName': 'Laura',
                  'lastName': 'Paez',
                  'specialties': ['Medicina General'],
                },
                'vitals': {
                  'systolicBP': 120,
                  'diastolicBP': 80,
                  'weight': 68.5,
                  'temperature': 36.5,
                },
                'soap': {
                  'subjective': 'Asintomática',
                  'objective': 'PA normal',
                  'assessment': 'Hipertensión compensada',
                  'plan': 'Enalapril 10mg',
                },
              },
            ],
            'medicalProblems': [
              {
                '_id': 'prob_1',
                'patientId': 'pac_123',
                'title': 'Hipertensión Arterial Primaria',
                'category': 'chronic',
                'diagnosisDate': '2024-05-10T00:00:00.000Z',
                'isActive': true,
                'encounterId': 'enc_001',
              },
            ],
            'prescriptions': [
              {
                'encounterId': 'enc_001',
                'date': '2026-07-10T10:30:00.000Z',
                'practitioner': 'Laura Paez',
                'reasonForVisit': 'Control anual',
                'planInstructions': 'Enalapril 10mg',
              },
            ],
          },
        );

        final onlineHistory = await repo.getMedicalHistory();
        expect(onlineHistory.encounters, hasLength(1));

        final storedRow = await dao.getById('history_snapshot');
        expect(storedRow, isNotNull);
        expect(storedRow!.encryptedPayload, isNot(contains('Enalapril')));

        repo.clearCache();
        when(() => mockService.getMedicalHistory())
            .thenThrow(Exception('Offline'));

        final offlineHistory = await repo.getMedicalHistory(forceRefresh: true);
        expect(offlineHistory.encounters.first.id, equals('enc_001'));
        expect(
          offlineHistory.medicalProblems.first.title,
          equals('Hipertensión Arterial Primaria'),
        );
        expect(
          offlineHistory.prescriptions.first.planInstructions,
          equals('Enalapril 10mg'),
        );
      });
    });
  });
}
