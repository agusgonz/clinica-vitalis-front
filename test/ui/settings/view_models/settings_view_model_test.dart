import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:clinica_vitalis_app/ui/core/utils/dni_validator.dart';
import 'package:clinica_vitalis_app/ui/settings/view_models/settings_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';

void main() {
  group('SettingsViewModel', () {
    late MockPatientRepository mockPatientRepository;
    late SettingsViewModel viewModel;

    setUp(() {
      mockPatientRepository = MockPatientRepository();
      viewModel = SettingsViewModel(patientRepository: mockPatientRepository);
    });

    test('inicia con status loading, patient nulo y valores de visualización por defecto', () {
      expect(viewModel.status, equals(LoadingStatus.loading));
      expect(viewModel.isLoading, isTrue);
      expect(viewModel.hasError, isFalse);
      expect(viewModel.isSaving, isFalse);
      expect(viewModel.patient, isNull);
      expect(viewModel.errorMessage, isNull);

      expect(viewModel.displayName, equals(SettingsViewModel.defaultName));
      expect(viewModel.displayDni, equals(SettingsViewModel.defaultDni));
      expect(
        viewModel.displayBirthDate,
        equals(SettingsViewModel.defaultBirthDate),
      );
      expect(viewModel.displaySex, equals(SettingsViewModel.defaultSex));
      expect(viewModel.displayPhone, equals(SettingsViewModel.defaultPhone));
      expect(viewModel.displayEmail, equals(SettingsViewModel.defaultEmail));
      expect(
        viewModel.displayAddress,
        equals(SettingsViewModel.defaultAddress),
      );
      expect(viewModel.displayPlan, equals(SettingsViewModel.defaultPlan));
      expect(
        viewModel.displayPhotoUrl,
        equals(SettingsViewModel.defaultPhotoUrl),
      );
    });

    test('load() carga el perfil del paciente, cambia status a success y expone sus datos', () async {
      when(() => mockPatientRepository.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);

      final states = <LoadingStatus>[];
      viewModel.addListener(() => states.add(viewModel.status));

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.hasError, isFalse);
      expect(viewModel.errorMessage, isNull);
      expect(states, equals([LoadingStatus.loading, LoadingStatus.success]));
      expect(viewModel.patient, equals(TestFixtures.patient));

      expect(viewModel.displayName, equals('María González'));
      expect(viewModel.displayDni, equals('38.492.102'));
      expect(viewModel.displayBirthDate, equals('15/04/1994'));
      expect(viewModel.displaySex, equals('Femenino'));
      expect(viewModel.displayPhone, equals('+54 9 11 4567-8901'));
      expect(viewModel.displayEmail, equals('maria.gonzalez@email.com'));
      expect(viewModel.displayAddress, equals('Av. Santa Fe 1234, CABA'));
      expect(viewModel.displayPlan, equals('Plan OSDE 310'));
      expect(
        viewModel.displayPhotoUrl,
        equals('https://example.com/patient.jpg'),
      );
    });

    test(
      'load(forceRefresh: true) solicita recarga forzada al repositorio',
      () async {
        when(() => mockPatientRepository.getProfile(forceRefresh: true))
            .thenAnswer((_) async => TestFixtures.patient);

        await viewModel.load(forceRefresh: true);

        expect(viewModel.status, equals(LoadingStatus.success));
        verify(() => mockPatientRepository.getProfile(forceRefresh: true))
            .called(1);
      },
    );

    test('load() cambia status a error y registra errorMessage si getProfile lanza excepción', () async {
      when(() => mockPatientRepository.getProfile())
          .thenThrow(Exception('Error'));

      await viewModel.load();

      expect(viewModel.status, equals(LoadingStatus.error));
      expect(viewModel.hasError, isTrue);
      expect(viewModel.patient, isNull);
      expect(viewModel.errorMessage, isNotNull);
    });

    test('updateProfile() actualiza los datos del paciente y retorna true en caso de éxito', () async {
      final updatedPatient = TestFixtures.patient.copyWith(
        phone: '+54 9 11 9999-0000',
        email: 'maria.nueva@email.com',
      );

      when(
        () => mockPatientRepository.updateProfile(
          phone: '+54 9 11 9999-0000',
          email: 'maria.nueva@email.com',
        ),
      ).thenAnswer((_) async => updatedPatient);

      final savingStates = <bool>[];
      viewModel.addListener(() => savingStates.add(viewModel.isSaving));

      final result = await viewModel.updateProfile(
        phone: '+54 9 11 9999-0000',
        email: 'maria.nueva@email.com',
      );

      expect(result, isTrue);
      expect(viewModel.isSaving, isFalse);
      expect(savingStates, equals([true, false]));
      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.patient, equals(updatedPatient));
      expect(viewModel.displayPhone, equals('+54 9 11 9999-0000'));
      expect(viewModel.displayEmail, equals('maria.nueva@email.com'));
    });

    test('updateProfile() retorna false y registra errorMessage cuando el repositorio falla', () async {
      when(
        () => mockPatientRepository.updateProfile(phone: any(named: 'phone')),
      ).thenThrow(Exception('Error al actualizar'));

      final result = await viewModel.updateProfile(phone: '+54 9 11 0000-0000');

      expect(result, isFalse);
      expect(viewModel.isSaving, isFalse);
      expect(viewModel.errorMessage, isNotNull);
    });

    test('logout() limpia la caché del repositorio, revoca el token FCM y restablece el estado del ViewModel', () async {
      final mockNotificationRepo = MockNotificationRepository();
      when(() => mockNotificationRepo.unregisterDeviceToken())
          .thenAnswer((_) async => true);
      when(() => mockPatientRepository.getProfile())
          .thenAnswer((_) async => TestFixtures.patient);
      when(() => mockPatientRepository.clearCache()).thenReturn(null);

      final vm = SettingsViewModel(
        patientRepository: mockPatientRepository,
        notificationRepository: mockNotificationRepo,
      );

      await vm.load();
      expect(vm.patient, isNotNull);

      await vm.logout();

      expect(vm.patient, isNull);
      expect(vm.errorMessage, isNull);
      expect(vm.status, equals(LoadingStatus.initial));
      verify(() => mockPatientRepository.clearCache()).called(1);
      verify(() => mockNotificationRepo.unregisterDeviceToken()).called(1);
    });

    test('validateDniInRealTime() y updateProfile() validan el formato de DNI argentino (7-8 dígitos)', () async {
      expect(viewModel.isDniValid('38492102'), isTrue);
      expect(viewModel.isDniValid('1234567'), isTrue);
      expect(viewModel.isDniValid('12345'), isFalse);

      expect(
        viewModel.validateDniInRealTime('ABC1234'),
        equals(DniValidator.nonNumericErrorMessage),
      );
      expect(
        viewModel.dniValidationError,
        equals(DniValidator.nonNumericErrorMessage),
      );

      final result = await viewModel.updateProfile(dni: '12345');
      expect(result, isFalse);
      expect(
        viewModel.errorMessage,
        equals(DniValidator.invalidLengthErrorMessage),
      );
      verifyNever(
        () => mockPatientRepository.updateProfile(dni: any(named: 'dni')),
      );
    });

    test('requestNotificationPermissions retorna true y actualiza estado cuando el repositorio concede el permiso', () async {
      final mockNotificationRepo = MockNotificationRepository();
      when(() => mockNotificationRepo.requestNotificationPermission())
          .thenAnswer((_) async => true);

      final vm = SettingsViewModel(
        patientRepository: mockPatientRepository,
        notificationRepository: mockNotificationRepo,
      );

      final granted = await vm.requestNotificationPermissions();

      expect(granted, isTrue);
      expect(vm.notificationsEnabled, isTrue);
      verify(() => mockNotificationRepo.requestNotificationPermission())
          .called(1);
    });

    test('requestNotificationPermissions retorna false y maneja degradación cuando el repositorio deniega el permiso', () async {
      final mockNotificationRepo = MockNotificationRepository();
      when(() => mockNotificationRepo.requestNotificationPermission())
          .thenAnswer((_) async => false);

      final vm = SettingsViewModel(
        patientRepository: mockPatientRepository,
        notificationRepository: mockNotificationRepo,
      );

      final granted = await vm.requestNotificationPermissions();

      expect(granted, isFalse);
      expect(vm.notificationsEnabled, isFalse);
    });

    test('requestNotificationPermissions retorna false ante error de plataforma (excepción)', () async {
      final mockNotificationRepo = MockNotificationRepository();
      when(() => mockNotificationRepo.requestNotificationPermission())
          .thenThrow(Exception('Platform error'));

      final vm = SettingsViewModel(
        patientRepository: mockPatientRepository,
        notificationRepository: mockNotificationRepo,
      );

      final granted = await vm.requestNotificationPermissions();

      expect(granted, isFalse);
    });
  });
}
