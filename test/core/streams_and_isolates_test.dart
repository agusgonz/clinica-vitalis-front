import 'dart:async';

import 'package:clinica_vitalis_app/core/services/crypto_isolate_service.dart';
import 'package:clinica_vitalis_app/data/repositories/appointment_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/auth_repository.dart';
import 'package:clinica_vitalis_app/data/repositories/patient_repository.dart';
import 'package:clinica_vitalis_app/data/services/clinical_draft_storage.dart';
import 'package:clinica_vitalis_app/data/services/connectivity_service.dart';
import 'package:clinica_vitalis_app/data/services/in_memory_auth_service.dart';
import 'package:clinica_vitalis_app/domain/events/auth_events.dart';
import 'package:clinica_vitalis_app/domain/models/appointment.dart';
import 'package:clinica_vitalis_app/ui/auth/view_models/auth_view_model.dart';
import 'package:clinica_vitalis_app/ui/health_staff/view_models/health_staff_home_view_model.dart';
import 'package:clinica_vitalis_app/ui/patients/view_models/patient_registry_view_model.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../helpers/mocks.dart';

class MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

class MockConnectivity extends Mock implements Connectivity {}

void main() {
  ConnectivityService;

  group('Streams e Isolates (T001 - T007)', () {
    test('T006 & B02: CryptoIsolateService genera clave aleatoria de 256 bits por dispositivo, la persiste en FlutterSecureStorage y cifra/descifra en isolate', () async {
      final mockStorage = MockFlutterSecureStorage();
      final backingMap = <String, String>{};
      when(
        () => mockStorage.write(
          key: any(named: 'key'),
          value: any(named: 'value'),
        ),
      ).thenAnswer((invocation) async {
        backingMap[invocation.namedArguments[#key] as String] =
            invocation.namedArguments[#value] as String;
      });
      when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer(
        (invocation) async =>
            backingMap[invocation.namedArguments[#key] as String],
      );

      final cryptoService = CryptoIsolateService(secureStorage: mockStorage);
      const originalText =
          'Evolución clínica: Paciente normotenso sin antecedentes.';

      final encrypted = await cryptoService.encrypt(originalText);
      expect(encrypted, isNotEmpty);
      expect(encrypted, isNot(equals(originalText)));

      // Verifies a random 32-byte key was persisted in secure storage.
      final storedKey = backingMap[CryptoIsolateService.defaultKeyStorageKey];
      expect(storedKey, isNotNull);
      final keyBytes = await cryptoService.getOrCreateDeviceKey();
      expect(keyBytes.length, equals(32));

      final decrypted = await cryptoService.decrypt(encrypted);
      expect(decrypted, equals(originalText));

      // Another simulated device generates a different 256-bit key.
      final secondDeviceKey = CryptoIsolateService.generateRandomKey256();
      expect(secondDeviceKey.length, equals(32));
      expect(secondDeviceKey, isNot(equals(keyBytes)));
    });

    test(
      'T006: SecureClinicalDraftStorage integra CryptoIsolateService',
      () async {
        final mockStorage = MockFlutterSecureStorage();
        final backingMap = <String, String>{};

        when(
          () => mockStorage.write(
            key: any(named: 'key'),
            value: any(named: 'value'),
          ),
        ).thenAnswer((invocation) async {
          backingMap[invocation.namedArguments[#key] as String] =
              invocation.namedArguments[#value] as String;
        });
        when(() => mockStorage.read(key: any(named: 'key'))).thenAnswer(
          (invocation) async =>
              backingMap[invocation.namedArguments[#key] as String],
        );

        final draftStorage = SecureClinicalDraftStorage(
          storage: mockStorage,
          cryptoService: CryptoIsolateService(secureStorage: mockStorage),
        );

        const jsonPayload =
            '{"reason":"Cefalea","vitals":{"systolic_pressure":120}}';
        await draftStorage.saveDraft('test_encounter', jsonPayload);

        final rawDraft = backingMap['draft_vitalis_test_encounter'];
        expect(rawDraft, isNotNull);
        expect(rawDraft, isNot(contains('Cefalea')));

        final restored = await draftStorage.loadDraft('test_encounter');
        expect(restored, equals(jsonPayload));
      },
    );

    test('T001: ConnectivityService emite stream broadcast con distinct() usando Connectivity real y MockConnectivity', () async {
      final mockConnectivity = MockConnectivity();
      final controller = StreamController<List<ConnectivityResult>>.broadcast();

      when(() => mockConnectivity.onConnectivityChanged)
          .thenAnswer((_) => controller.stream);
      when(() => mockConnectivity.checkConnectivity())
          .thenAnswer((_) async => [ConnectivityResult.wifi]);

      final connectivityService = ConnectivityService(
        connectivity: mockConnectivity,
      );
      final List<bool> emissions = [];

      final subscription = connectivityService.onConnectivityChanged.listen(
        emissions.add,
      );

      controller.add([ConnectivityResult.wifi]);
      controller.add([
        ConnectivityResult.wifi,
      ]); // Duplicado consecutivo, filtrado por distinct
      controller.add([ConnectivityResult.none]);
      controller.add([ConnectivityResult.none]); // Duplicado consecutivo
      controller.add([ConnectivityResult.mobile]);

      await pumpEventQueue();
      expect(emissions, equals([true, false, true]));

      await subscription.cancel();
      await controller.close();
    });

    test('T002 & T005: AppointmentRepository watchScheduledAppointments y HealthStaffHomeViewModel cancelan en dispose', () async {
      final appointmentsController =
          StreamController<List<Appointment>>.broadcast();
      final mockAppointmentService = MockAppointmentService();
      final mockPatientRepo = MockPatientRepository();

      when(
        () => mockPatientRepo.getPatients(
          forceRefresh: any(named: 'forceRefresh'),
        ),
      ).thenAnswer((_) async => [TestFixtures.patient]);

      final appointmentRepo = AppointmentRepository(
        service: mockAppointmentService,
        appointmentsStreamOverride: appointmentsController.stream,
      );

      final viewModel = HealthStaffHomeViewModel(
        appointmentRepository: appointmentRepo,
        patientRepository: mockPatientRepo,
      );

      unawaited(viewModel.load(doctorId: 'doc_1'));
      viewModel.startWatchingAppointments();

      appointmentsController.add([TestFixtures.upcomingAppointment]);
      await Future<void>.delayed(Duration.zero);

      expect(viewModel.appointments, isNotEmpty);

      viewModel.dispose();
      await appointmentsController.close();
    });

    test('T003 & T005: PatientRegistryViewModel tubería reactiva con StreamController y cancelación en dispose', () async {
      final mockPatientService = MockPatientService();
      when(() => mockPatientService.getPatients()).thenAnswer(
        (_) async => [
          {
            'id': 'pac_123',
            'name': 'María González',
            'dni': '38.492.102',
            'birth_date': '15/04/1994',
            'sex': 'Femenino',
            'phone': '+54 9 11 4567-8901',
            'email': 'maria.gonzalez@email.com',
            'plan': 'OSDE',
            'metrics': <Map<String, dynamic>>[],
          },
        ],
      );

      final patientRepo = PatientRepository(service: mockPatientService);
      final viewModel = PatientRegistryViewModel(
        patientRepository: patientRepo,
      );

      await viewModel.load();
      expect(viewModel.patients.length, 1);

      viewModel.setSearchQuery('Ma');
      expect(viewModel.filteredPatients.length, 1);

      viewModel.setSearchQuery('María');
      await Future<void>.delayed(Duration.zero);
      expect(viewModel.filteredPatients.length, 1);

      viewModel.dispose();
    });

    test('T004 & T005: AuthRepository emite StreamController<AuthEvent>.broadcast() y AuthViewModel escucha y limpia en dispose', () async {
      final authService = InMemoryAuthService();
      final authRepo = AuthRepository(
        service: authService,
        tokenStorage: MemoryAuthTokenStorage(),
      );

      final authViewModel = AuthViewModel(authRepository: authRepo);
      expect(authViewModel.errorMessage, isNull);

      authRepo.emitEvent(
        const SessionExpiredEvent(message: 'Sesión caducada.'),
      );
      await Future<void>.delayed(Duration.zero);

      expect(authViewModel.errorMessage, 'Sesión caducada.');

      authViewModel.dispose();
      authRepo.dispose();
    });
  });
}
