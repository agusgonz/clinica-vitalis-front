import 'package:clinica_vitalis_app/core/platform/app_capabilities.dart';
import 'package:clinica_vitalis_app/core/services/clinical_event_bus.dart';
import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/domain/events/clinical_events.dart';
import 'package:clinica_vitalis_app/ui/auth/view_models/auth_view_model.dart';
import 'package:clinica_vitalis_app/ui/core/enums/loading_status.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../../helpers/mocks.dart';
import '../../../helpers/platform_fakes.dart';

void main() {
  group('AuthViewModel', () {
    late MockAuthRepository mockRepository;
    late AuthViewModel viewModel;

    setUp(() {
      mockRepository = MockAuthRepository();
      when(() => mockRepository.isAuthenticated).thenReturn(false);
      when(() => mockRepository.currentUser).thenReturn(null);

      viewModel = AuthViewModel(authRepository: mockRepository);
    });

    test('initial state starts unauthenticated without errors', () {
      expect(viewModel.status, equals(LoadingStatus.success));
      expect(viewModel.isLoading, isFalse);
      expect(viewModel.isAuthenticated, isFalse);
      expect(viewModel.currentUser, isNull);
      expect(viewModel.errorMessage, isNull);
    });

    test('login transitions loading -> success and returns true', () async {
      when(
        () => mockRepository.login(
          email: 'maria.gonzalez@email.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => TestFixtures.authUser);

      final statusHistory = <LoadingStatus>[];
      viewModel.addListener(() => statusHistory.add(viewModel.status));

      when(() => mockRepository.isAuthenticated).thenReturn(true);
      when(() => mockRepository.currentUser).thenReturn(TestFixtures.authUser);

      final success = await viewModel.login(
        email: 'maria.gonzalez@email.com',
        password: 'Password123!',
      );

      expect(success, isTrue);
      expect(viewModel.isAuthenticated, isTrue);
      expect(viewModel.currentUser, equals(TestFixtures.authUser));
      expect(viewModel.errorMessage, isNull);
      expect(
        statusHistory,
        equals([LoadingStatus.loading, LoadingStatus.success]),
      );
    });

    test(
      'login with invalid credentials sets error state and returns false',
      () async {
        when(
          () => mockRepository.login(
            email: 'maria.gonzalez@email.com',
            password: 'wrong',
          ),
        ).thenThrow(
          const AuthException(
            'Credenciales inválidas.',
            code: 'INVALID_CREDENTIALS',
          ),
        );

        final success = await viewModel.login(
          email: 'maria.gonzalez@email.com',
          password: 'wrong',
        );

        expect(success, isFalse);
        expect(viewModel.status, equals(LoadingStatus.error));
        expect(viewModel.errorMessage, equals('Credenciales inválidas.'));
        expect(viewModel.isAuthenticated, isFalse);
      },
    );

    test(
      'restoreSession toggles isRestoringSession while validating',
      () async {
        when(() => mockRepository.restoreSession())
            .thenAnswer((_) async => null);
        final restorationStates = <bool>[];
        viewModel.addListener(
          () => restorationStates.add(viewModel.isRestoringSession),
        );

        final restoration = viewModel.restoreSession();
        expect(viewModel.isRestoringSession, isTrue);
        await restoration;

        expect(viewModel.isRestoringSession, isFalse);
        expect(restorationStates, equals([true, false]));
        verify(() => mockRepository.restoreSession()).called(1);
      },
    );

    test(
      'register delegates full Spanish-aligned schema to repository',
      () async {
        when(
          () => mockRepository.register(
            email: 'lucia@example.com',
            password: 'Password123!',
            dni: '40123456',
            firstName: 'Lucía',
            lastName: 'Fernández',
            birthDate: '1990-01-15',
            gender: 'F',
            phone: '2615551234',
            address: 'San Martín 456',
          ),
        ).thenAnswer((_) async => TestFixtures.authUser);

        final success = await viewModel.register(
          email: 'lucia@example.com',
          password: 'Password123!',
          dni: '40123456',
          firstName: 'Lucía',
          lastName: 'Fernández',
          birthDate: '1990-01-15',
          gender: 'F',
          phone: '2615551234',
          address: 'San Martín 456',
        );

        expect(success, isTrue);
        expect(viewModel.status, equals(LoadingStatus.success));
        expect(viewModel.errorMessage, isNull);
      },
    );

    test(
      'logout limpia el estado, revoca el token FCM y llama a repositorio',
      () async {
        final mockNotificationRepo = MockNotificationRepository();
        when(() => mockNotificationRepo.unregisterDeviceToken())
            .thenAnswer((_) async => true);
        when(() => mockRepository.logout()).thenAnswer((_) async {});

        final vm = AuthViewModel(
          authRepository: mockRepository,
          notificationRepository: mockNotificationRepo,
        );

        await vm.logout();

        expect(vm.status, equals(LoadingStatus.success));
        expect(vm.errorMessage, isNull);
        verify(() => mockRepository.logout()).called(1);
        verify(() => mockNotificationRepo.unregisterDeviceToken()).called(1);
      },
    );

    test('logout purges local cached data when policy requires it', () async {
      var purgeCount = 0;
      final viewModel = AuthViewModel(
        authRepository: mockRepository,
        purgeLocalCache: () => purgeCount++,
      );
      when(() => mockRepository.logout()).thenAnswer((_) async {});

      await viewModel.logout();

      expect(purgeCount, 1);
      expect(viewModel.status, LoadingStatus.success);
    });

    test('respeta la política que desactiva la purga de caché', () async {
      var purgeCount = 0;
      final viewModel = AuthViewModel(
        authRepository: mockRepository,
        policies: const FakePolicies(purgeCacheOnLogout: false),
        purgeLocalCache: () => purgeCount++,
      );
      when(() => mockRepository.logout()).thenAnswer((_) async {});

      await viewModel.logout();

      expect(purgeCount, 0);
    });

    test(
      'handleSessionExpired forces session cleanup and notifies listeners',
      () async {
        when(() => mockRepository.forceClearSession()).thenAnswer((_) async {});

        await viewModel.handleSessionExpired();

        verify(() => mockRepository.forceClearSession()).called(1);
        expect(viewModel.errorMessage, isNotNull);
      },
    );

    test('clearError clears active error message', () async {
      when(() => mockRepository.login(email: 'bad@email.com', password: '123'))
          .thenThrow(const AuthException('Error', code: 'ERR'));

      await viewModel.login(email: 'bad@email.com', password: '123');
      expect(viewModel.errorMessage, isNotNull);

      viewModel.clearError();
      expect(viewModel.errorMessage, isNull);
    });

    test('reacciona a SessionExpired en ClinicalEventBus limpiando sesion local sin disparar HTTP logout', () async {
      final eventBus = ClinicalEventBus();
      final mockNotificationRepo = MockNotificationRepository();
      var purgeCount = 0;
      when(() => mockRepository.isAuthenticated).thenReturn(true);
      when(() => mockRepository.currentUser).thenReturn(TestFixtures.authUser);
      when(() => mockRepository.forceClearSession()).thenAnswer((_) async {});

      final vm = AuthViewModel(
        authRepository: mockRepository,
        notificationRepository: mockNotificationRepo,
        purgeLocalCache: () => purgeCount++,
        eventBus: eventBus,
      );

      eventBus.emit(const SessionExpired());
      await pumpEventQueue();

      verify(() => mockRepository.forceClearSession()).called(1);
      verifyNever(() => mockRepository.logout());
      verifyNever(() => mockNotificationRepo.unregisterDeviceToken());
      expect(purgeCount, 1);
      expect(vm.errorMessage, isNotNull);
      vm.dispose();
      await eventBus.dispose();
    });

    test('login registra el token FCM con pushDevicePlatform tras autenticacion exitosa', () async {
      final mockNotificationRepo = MockNotificationRepository();
      final capabilities = AppCapabilities(
        isWeb: false,
        targetPlatform: TargetPlatform.android,
      );
      when(
        () => mockRepository.login(
          email: 'maria.gonzalez@email.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => TestFixtures.authUser);

      final vm = AuthViewModel(
        authRepository: mockRepository,
        notificationRepository: mockNotificationRepo,
        capabilities: capabilities,
      );

      final ok = await vm.login(
        email: 'maria.gonzalez@email.com',
        password: 'Password123!',
      );

      expect(ok, isTrue);
      verify(() => mockNotificationRepo.registerDeviceToken(device: 'android'))
          .called(1);
      vm.dispose();
    });

    test('register no intenta registrar el token FCM cuando no abre sesión autenticada', () async {
      final mockNotificationRepo = MockNotificationRepository();
      final capabilities = AppCapabilities(isWeb: true);
      when(
        () => mockRepository.register(
          email: 'lucia@example.com',
          password: 'Password123!',
          dni: '40123456',
          firstName: 'Lucía',
          lastName: 'Fernández',
          birthDate: '1990-01-15',
          gender: 'F',
        ),
      ).thenAnswer((_) async => TestFixtures.authUser);

      final vm = AuthViewModel(
        authRepository: mockRepository,
        notificationRepository: mockNotificationRepo,
        capabilities: capabilities,
      );

      final ok = await vm.register(
        email: 'lucia@example.com',
        password: 'Password123!',
        dni: '40123456',
        firstName: 'Lucía',
        lastName: 'Fernández',
        birthDate: '1990-01-15',
        gender: 'F',
      );

      expect(ok, isTrue);
      expect(vm.errorMessage, isNull);
      verifyNever(
        () => mockNotificationRepo.registerDeviceToken(
          token: any(named: 'token'),
          device: any(named: 'device'),
        ),
      );
      vm.dispose();
    });
  });
}
