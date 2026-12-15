import 'dart:async';

import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/repositories/auth_repository.dart';
import 'package:clinica_vitalis_app/domain/events/auth_events.dart';
import 'package:clinica_vitalis_app/domain/models/auth_user.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

import '../../helpers/mocks.dart';

void main() {
  group('AuthRepository', () {
    late MockAuthService mockService;
    late MemoryAuthTokenStorage tokenStorage;
    late AuthRepository repository;

    final rawLoginPatientResponse = {
      'user': {
        'id': 'usr_pac_1',
        'email': 'maria.gonzalez@email.com',
        'role': 'patient',
        'profileId': 'pac_123',
      },
      'tokens': {
        'accessToken': 'access-token-1',
        'refreshToken': 'refresh-token-1',
      },
    };

    final rawMePatientResponse = {
      'id': 'usr_pac_1',
      'email': 'maria.gonzalez@email.com',
      'role': 'patient',
      'profileId': 'pac_123',
      'profileModel': 'Patient',
      'profile': {
        '_id': 'pac_123',
        'userId': 'usr_pac_1',
        'dni': '38492102',
        'firstName': 'María',
        'lastName': 'González',
        'birthDate': '1994-04-15',
        'gender': 'F',
      },
    };

    final rawDoctorResponse = {
      'user': {
        'id': 'usr_doc_1',
        'email': 'roberto.gomez@vitalis.com',
        'role': 'practitioner',
        'profileId': 'doc_1',
      },
      'tokens': {
        'accessToken': 'access-token-doc',
        'refreshToken': 'refresh-token-doc',
      },
    };

    setUp(() {
      mockService = MockAuthService();
      tokenStorage = MemoryAuthTokenStorage();
      repository = AuthRepository(
        service: mockService,
        tokenStorage: tokenStorage,
      );
    });

    test('starts unauthenticated with null user and token', () {
      expect(repository.isAuthenticated, isFalse);
      expect(repository.currentUser, isNull);
      expect(repository.token, isNull);
    });

    test(
      'login persists access and refresh tokens and maps backend patient user',
      () async {
        when(
          () => mockService.login(
            email: 'maria.gonzalez@email.com',
            password: 'Password123!',
          ),
        ).thenAnswer((_) async => rawLoginPatientResponse);

        final user = await repository.login(
          email: 'maria.gonzalez@email.com',
          password: 'Password123!',
        );

        expect(user.id, equals('usr_pac_1'));
        expect(user.profileId, equals('pac_123'));
        expect(user.email, equals('maria.gonzalez@email.com'));
        expect(user.role, equals(UserRole.patient));

        expect(repository.isAuthenticated, isTrue);
        expect(repository.currentUser, equals(user));
        expect(repository.token, equals('access-token-1'));
        expect(tokenStorage.token, equals('access-token-1'));
        expect(tokenStorage.refreshToken, equals('refresh-token-1'));
      },
    );

    test('login maps practitioner role to UserRole.healthStaff', () async {
      when(
        () => mockService.login(
          email: 'roberto.gomez@vitalis.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => rawDoctorResponse);

      final user = await repository.login(
        email: 'roberto.gomez@vitalis.com',
        password: 'Password123!',
      );

      expect(user.role, equals(UserRole.healthStaff));
      expect(user.profileId, equals('doc_1'));
    });

    test('login enriches user profile from /auth/me when login payload omits profile details', () async {
      when(
        () => mockService.login(
          email: 'maria.gonzalez@email.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => rawLoginPatientResponse);
      when(() => mockService.getCurrentUser())
          .thenAnswer((_) async => rawMePatientResponse);

      final user = await repository.login(
        email: 'maria.gonzalez@email.com',
        password: 'Password123!',
      );

      expect(user.role, equals(UserRole.patient));
      expect(user.profileId, equals('pac_123'));
      expect(user.name, equals('María González'));
      expect(user.dni, equals('38492102'));
      expect(repository.currentUser, equals(user));
      verify(() => mockService.getCurrentUser()).called(1);
    });

    test(
      'login normalizes case and whitespace in RBAC role variants',
      () async {
        final variants = <String, UserRole>{
          ' PATIENT ': UserRole.patient,
          'ADMIN': UserRole.administrative,
          ' Administrative ': UserRole.administrative,
          'PRACTITIONER': UserRole.healthStaff,
          'HealthStaff': UserRole.healthStaff,
          '  healthstaff ': UserRole.healthStaff,
        };

        for (final entry in variants.entries) {
          when(
            () => mockService.login(
              email: 'user@vitalis.com',
              password: 'Password123!',
            ),
          ).thenAnswer(
            (_) async => {
              'user': {
                'id': 'usr_role_test',
                'email': 'user@vitalis.com',
                'role': entry.key,
              },
              'tokens': {'accessToken': 'tok_${entry.key}'},
            },
          );

          final user = await repository.login(
            email: 'user@vitalis.com',
            password: 'Password123!',
          );
          expect(
            user.role,
            equals(entry.value),
            reason: 'Role: "${entry.key}"',
          );
        }
      },
    );

    test(
      'rechaza el perfil solicitado si el rol de las credenciales no coincide',
      () async {
        when(
          () => mockService.login(
            email: 'maria.gonzalez@email.com',
            password: 'Password123!',
          ),
        ).thenAnswer((_) async => rawLoginPatientResponse);

        await expectLater(
          () => repository.login(
            email: 'maria.gonzalez@email.com',
            password: 'Password123!',
            expectedRole: UserRole.administrative,
          ),
          throwsA(
            isA<AuthException>().having(
              (error) => error.code,
              'code',
              'ROLE_MISMATCH',
            ),
          ),
        );

        expect(repository.isAuthenticated, isFalse);
        expect(tokenStorage.token, isNull);
      },
    );

    test(
      'login propagates AuthException when credentials are invalid',
      () async {
        when(
          () => mockService.login(
            email: 'maria.gonzalez@email.com',
            password: 'wrong',
          ),
        ).thenThrow(
          const AuthException(
            'Credenciales inválidas.',
            code: 'INVALID_CREDENTIALS',
          ),
        );

        expect(
          () => repository.login(
            email: 'maria.gonzalez@email.com',
            password: 'wrong',
          ),
          throwsA(isA<AuthException>()),
        );
        expect(repository.isAuthenticated, isFalse);
      },
    );

    test('register creates account without opening a local session', () async {
      when(
        () => mockService.register(
          email: 'lucia@email.com',
          password: 'Password123!',
          dni: '40111222',
          firstName: 'Lucía',
          lastName: 'Fernández',
          birthDate: '1990-01-15',
          gender: 'F',
          phone: '2615551234',
          address: 'San Martín 456',
        ),
      ).thenAnswer(
        (_) async => {
          'user': {
            'id': 'usr_new',
            'email': 'lucia@email.com',
            'role': 'patient',
            'patientId': 'pac_new',
          },
          'tokens': {
            'accessToken': 'new-access',
            'refreshToken': 'new-refresh',
          },
        },
      );

      final user = await repository.register(
        email: 'lucia@email.com',
        password: 'Password123!',
        dni: '40111222',
        firstName: 'Lucía',
        lastName: 'Fernández',
        birthDate: '1990-01-15',
        gender: 'F',
        phone: '2615551234',
        address: 'San Martín 456',
      );

      expect(user.id, equals('usr_new'));
      expect(user.profileId, equals('pac_new'));
      expect(repository.isAuthenticated, isFalse);
      expect(repository.currentUser, isNull);
      expect(tokenStorage.token, isNull);
    });

    test(
      'restoreSession fetches /auth/me and maps English profile fields',
      () async {
        tokenStorage.token = 'access-token-1';
        tokenStorage.refreshToken = 'refresh-token-1';
        when(() => mockService.getCurrentUser())
            .thenAnswer((_) async => rawMePatientResponse);

        final user = await repository.restoreSession();

        expect(user, isNotNull);
        expect(user!.id, equals('usr_pac_1'));
        expect(user.profileId, equals('pac_123'));
        expect(user.dni, equals('38492102'));
        expect(user.name, equals('María González'));
        expect(repository.isAuthenticated, isTrue);
        expect(repository.token, equals('access-token-1'));
      },
    );

    test('restoreSession clears tokens when validation fails with 401/invalid token', () async {
      tokenStorage.token = 'expired-access';
      tokenStorage.refreshToken = 'expired-refresh';
      when(() => mockService.getCurrentUser()).thenThrow(
        const AuthException('Session expired.', code: 'UNAUTHORIZED'),
      );

      final user = await repository.restoreSession();

      expect(user, isNull);
      expect(repository.isAuthenticated, isFalse);
      expect(tokenStorage.token, isNull);
      expect(tokenStorage.refreshToken, isNull);
      expect(tokenStorage.deleteCount, 1);
    });

    test('restoreSession clears tokens on UnauthorizedException', () async {
      tokenStorage.token = 'expired-access';
      tokenStorage.refreshToken = 'expired-refresh';
      when(() => mockService.getCurrentUser())
          .thenThrow(const UnauthorizedException());

      final user = await repository.restoreSession();

      expect(user, isNull);
      expect(tokenStorage.token, isNull);
      expect(tokenStorage.refreshToken, isNull);
      expect(tokenStorage.deleteCount, 1);
    });

    test('restoreSession preserves local tokens on NetworkConnectionException and TimeoutNetworkException', () async {
      tokenStorage.token = 'valid-access';
      tokenStorage.refreshToken = 'valid-refresh';

      when(() => mockService.getCurrentUser())
          .thenThrow(const NetworkConnectionException());
      await repository.restoreSession();
      expect(tokenStorage.token, equals('valid-access'));
      expect(tokenStorage.refreshToken, equals('valid-refresh'));
      expect(tokenStorage.deleteCount, 0);

      when(() => mockService.getCurrentUser())
          .thenThrow(const TimeoutNetworkException());
      await repository.restoreSession();
      expect(tokenStorage.token, equals('valid-access'));
      expect(tokenStorage.refreshToken, equals('valid-refresh'));
      expect(tokenStorage.deleteCount, 0);

      when(() => mockService.getCurrentUser())
          .thenThrow(TimeoutException('Request timed out'));
      await repository.restoreSession();
      expect(tokenStorage.token, equals('valid-access'));
      expect(tokenStorage.refreshToken, equals('valid-refresh'));
      expect(tokenStorage.deleteCount, 0);
    });

    test(
      'refreshSession rotates access and refresh tokens via service',
      () async {
        tokenStorage.token = 'old-access';
        tokenStorage.refreshToken = 'old-refresh';
        when(() => mockService.refreshTokens(refreshToken: 'old-refresh'))
            .thenAnswer(
              (_) async => {
                'accessToken': 'new-access',
                'refreshToken': 'new-refresh',
              },
            );

        final nextAccess = await repository.refreshSession();

        expect(nextAccess, equals('new-access'));
        expect(tokenStorage.token, equals('new-access'));
        expect(tokenStorage.refreshToken, equals('new-refresh'));
        expect(repository.token, equals('new-access'));
      },
    );

    test('logout revokes refresh token and clears stored session', () async {
      when(
        () => mockService.login(
          email: 'maria.gonzalez@email.com',
          password: 'Password123!',
        ),
      ).thenAnswer((_) async => rawLoginPatientResponse);
      when(() => mockService.logout(refreshToken: 'refresh-token-1'))
          .thenAnswer((_) async {});

      await repository.login(
        email: 'maria.gonzalez@email.com',
        password: 'Password123!',
      );
      await repository.logout();

      expect(repository.isAuthenticated, isFalse);
      expect(repository.currentUser, isNull);
      expect(repository.token, isNull);
      expect(tokenStorage.token, isNull);
      expect(tokenStorage.refreshToken, isNull);
      verify(() => mockService.logout(refreshToken: 'refresh-token-1'))
          .called(1);
    });

    test('emits TokenExpiringEvent on refreshSession and SessionExpiredEvent when refresh or restore fails with 401', () async {
      final emitted = <AuthEvent>[];
      final sub = repository.events.listen(emitted.add);

      tokenStorage.token = 'old-access';
      tokenStorage.refreshToken = 'old-refresh';
      when(() => mockService.refreshTokens(refreshToken: 'old-refresh'))
          .thenThrow(const UnauthorizedException());

      await expectLater(
        () => repository.refreshSession(),
        throwsA(isA<UnauthorizedException>()),
      );
      await pumpEventQueue();

      expect(emitted.whereType<TokenExpiringEvent>(), hasLength(1));
      expect(emitted.whereType<SessionExpiredEvent>(), hasLength(1));

      emitted.clear();
      tokenStorage.token = 'expired-access';
      when(() => mockService.getCurrentUser())
          .thenThrow(const UnauthorizedException());

      await repository.restoreSession();
      await pumpEventQueue();

      expect(emitted.whereType<SessionExpiredEvent>(), hasLength(1));
      await sub.cancel();
    });
  });
}
