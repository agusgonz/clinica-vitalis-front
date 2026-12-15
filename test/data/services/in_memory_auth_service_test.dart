import 'package:clinica_vitalis_app/data/network/exceptions/api_exception.dart';
import 'package:clinica_vitalis_app/data/services/in_memory_auth_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('InMemoryAuthService', () {
    late InMemoryAuthService service;

    setUp(() {
      service = InMemoryAuthService(simulatedDelay: Duration.zero);
    });

    test('login authenticates seeded patient and returns tokens', () async {
      final result = await service.login(
        email: '  Maria.Gonzalez@Email.com ',
        password: 'Password123!',
      );

      final user = result['user'] as Map<String, dynamic>;
      final tokens = result['tokens'] as Map<String, dynamic>;

      expect(user['role'], equals('patient'));
      expect(user['profileId'], equals('pac_123'));
      expect(tokens['accessToken'], isA<String>());
      expect(tokens['refreshToken'], isA<String>());
    });

    test('login throws AuthException on invalid credentials', () async {
      await expectLater(
        () =>
            service.login(email: 'maria.gonzalez@email.com', password: 'wrong'),
        throwsA(
          isA<AuthException>().having(
            (e) => e.code,
            'code',
            'INVALID_CREDENTIALS',
          ),
        ),
      );
    });

    test('register creates new patient and rejects duplicates', () async {
      final uniqueSuffix = DateTime.now().microsecondsSinceEpoch;
      final email = 'nuevo.$uniqueSuffix@vitalis.com';
      final dni = '${40000000 + (uniqueSuffix % 9999999)}';

      final created = await service.register(
        email: email,
        password: 'Password123!',
        dni: dni,
        firstName: 'Lucía',
        lastName: 'Paz',
        birthDate: '1992-08-10',
        gender: 'F',
      );

      expect(created['user']['role'], equals('patient'));

      await expectLater(
        () => service.register(
          email: email,
          password: 'Password123!',
          dni: dni,
          firstName: 'Lucía',
          lastName: 'Paz',
          birthDate: '1992-08-10',
          gender: 'F',
        ),
        throwsA(isA<AuthException>().having((e) => e.code, 'code', 'CONFLICT')),
      );
    });

    test(
      'refreshTokens rotates valid refresh token and rejects invalid ones',
      () async {
        final loginResult = await service.login(
          email: 'admin@vitalis.com',
          password: 'Admin1234!',
        );
        final refreshToken = loginResult['tokens']['refreshToken'] as String;

        final refreshed = await service.refreshTokens(
          refreshToken: refreshToken,
        );
        expect(refreshed['accessToken'], startsWith('mock.access.'));
        expect(refreshed['refreshToken'], startsWith('mock.refresh.'));

        await expectLater(
          () => service.refreshTokens(refreshToken: 'invalid_token'),
          throwsA(isA<AuthException>()),
        );
      },
    );

    test('getCurrentUser returns active user without password and logout clears it', () async {
      await service.login(
        email: 'carlos.mendoza@vitalis.com',
        password: 'Password123!',
      );

      final me = await service.getCurrentUser();
      expect(me['email'], equals('carlos.mendoza@vitalis.com'));
      expect(me.containsKey('password'), isFalse);

      await service.logout();
      final fallbackMe = await service.getCurrentUser();
      expect(fallbackMe['email'], equals('maria.gonzalez@email.com'));
    });
  });
}
