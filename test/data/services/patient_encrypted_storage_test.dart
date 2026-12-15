import 'package:clinica_vitalis_app/core/services/crypto_isolate_service.dart';
import 'package:clinica_vitalis_app/data/services/patient_encrypted_storage.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/domain/models/doctor.dart';
import 'package:clinica_vitalis_app/domain/models/medical_document.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PatientEncryptedStorage Tests', () {
    const doctor = Doctor(
      id: 'doc_1',
      name: 'Dr. Gregory House',
      specialty: 'Diagnóstico',
      branch: 'Central',
      photoUrl: 'https://example.com/doc.jpg',
    );

    const appointment = Appointment(
      id: 'app_1',
      doctor: doctor,
      patientId: 'pac_123',
      dateTime: '2026-12-01 - 10:00 hs',
      office: 'Consultorio 4',
      branch: 'Sede Central',
      reason: 'Control anual',
      status: AppointmentStatus.booked,
      isUpcoming: true,
    );

    const prescription = MedicalDocument(
      id: 'doc_1',
      title: 'Ibuprofeno 600mg',
      subtitle: 'Dr. Gregory House - 1 cada 8 hs',
      type: DocumentType.prescription,
      date: '18/11/2026',
      buttonLabel: 'Ver Receta',
    );

    group('InMemoryPatientEncryptedStorage', () {
      late InMemoryPatientEncryptedStorage storage;

      setUp(() {
        storage = InMemoryPatientEncryptedStorage();
      });

      test('guarda y recupera turnos y recetas', () async {
        await storage.saveAppointments([appointment]);
        await storage.savePrescriptions([prescription]);

        final loadedAppointments = await storage.loadAppointments();
        final loadedPrescriptions = await storage.loadPrescriptions();

        expect(loadedAppointments, isNotNull);
        expect(loadedAppointments!.length, equals(1));
        expect(loadedAppointments.first.id, equals('app_1'));
        expect(
          loadedAppointments.first.doctor.name,
          equals('Dr. Gregory House'),
        );

        expect(loadedPrescriptions, isNotNull);
        expect(loadedPrescriptions!.length, equals(1));
        expect(loadedPrescriptions.first.id, equals('doc_1'));
        expect(
          loadedPrescriptions.first.type,
          equals(DocumentType.prescription),
        );

        expect(await storage.loadLastSync('appointments'), isNotNull);
        expect(await storage.loadLastSync('prescriptions'), isNotNull);
      });

      test(
        'clearAppointments y clearPrescriptions eliminan selectivamente',
        () async {
          await storage.clearAppointments();
          await storage.saveAppointments([appointment]);
          await storage.savePrescriptions([prescription]);

          await storage.clearAppointments();
          expect(await storage.loadAppointments(), isNull);
          expect(await storage.loadPrescriptions(), isNotNull);

          await storage.clearPrescriptions();
          expect(await storage.loadPrescriptions(), isNull);
        },
      );

      test(
        'clearAll elimina todos los datos y marcas de sincronización',
        () async {
          await storage.saveAppointments([appointment]);
          await storage.savePrescriptions([prescription]);

          await storage.clearAll();
          expect(await storage.loadAppointments(), isNull);
          expect(await storage.loadPrescriptions(), isNull);
          expect(await storage.loadLastSync('appointments'), isNull);
        },
      );
    });

    group('SecurePatientEncryptedStorage con cifrado AES-256', () {
      late MockFlutterSecureStorage mockStorage;
      late SecurePatientEncryptedStorage storage;
      late Map<String, String> internalStorage;

      setUp(() {
        mockStorage = MockFlutterSecureStorage();
        internalStorage = {};

        when(
          () => mockStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((invocation) async {
          final key = invocation.namedArguments[#key] as String;
          final value = invocation.namedArguments[#value] as String;
          internalStorage[key] = value;
        });

        when(() => mockStorage.read(key: any(named: 'key')))
            .thenAnswer((invocation) async {
              final key = invocation.namedArguments[#key] as String;
              return internalStorage[key];
            });

        when(() => mockStorage.delete(key: any(named: 'key')))
            .thenAnswer((invocation) async {
              final key = invocation.namedArguments[#key] as String;
              internalStorage.remove(key);
            });

        when(() => mockStorage.readAll())
            .thenAnswer((_) async => internalStorage);

        storage = SecurePatientEncryptedStorage(
          storage: mockStorage,
          cryptoService: CryptoIsolateService(secureStorage: mockStorage),
        );
      });

      test(
        'cifra con AES-256 (no texto plano en storage) y recupera turnos',
        () async {
          await storage.saveAppointments([appointment]);

          // Verify persisted storage contains NO plaintext
          final rawValue = internalStorage['vitalis_enc_patient_appointments'];
          expect(rawValue, isNotNull);
          expect(rawValue, isNot(contains('Dr. Gregory House')));
          expect(rawValue, isNot(contains('app_1')));

          // Retrieve and decrypt
          final loaded = await storage.loadAppointments();
          expect(loaded, isNotNull);
          expect(loaded!.length, equals(1));
          expect(loaded.first.id, equals('app_1'));
          expect(loaded.first.doctor.name, equals('Dr. Gregory House'));
        },
      );

      test('cifra con AES-256 y recupera recetas', () async {
        await storage.savePrescriptions([prescription]);

        final rawValue = internalStorage['vitalis_enc_patient_prescriptions'];
        expect(rawValue, isNotNull);
        expect(rawValue, isNot(contains('Ibuprofeno')));

        final loaded = await storage.loadPrescriptions();
        expect(loaded, isNotNull);
        expect(loaded!.length, equals(1));
        expect(loaded.first.id, equals('doc_1'));
        expect(loaded.first.type, equals(DocumentType.prescription));
        expect(loaded.first.title, equals('Ibuprofeno 600mg'));
      });

      test('registra y lee marca de tiempo de sincronización', () async {
        final now = DateTime(2026, 11, 18, 15, 30);
        await storage.saveLastSync('appointments', now);

        final loaded = await storage.loadLastSync('appointments');
        expect(loaded, equals(now));
      });
    });
  });
}
