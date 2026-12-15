import 'package:clinica_vitalis_app/data/services/auth_token_storage.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _MockFlutterSecureStorage extends Mock implements FlutterSecureStorage {}

void main() {
  group('SecureAuthTokenStorage', () {
    late _MockFlutterSecureStorage mockStorage;
    late SecureAuthTokenStorage tokenStorage;

    setUp(() {
      mockStorage = _MockFlutterSecureStorage();
      tokenStorage = SecureAuthTokenStorage(storage: mockStorage);
    });

    test('writes and reads both access and refresh tokens', () async {
      when(
        () => mockStorage.write(key: 'auth_session_token', value: 'access_123'),
      ).thenAnswer((_) async {});
      when(
        () =>
            mockStorage.write(key: 'auth_refresh_token', value: 'refresh_456'),
      ).thenAnswer((_) async {});
      when(() => mockStorage.read(key: 'auth_session_token'))
          .thenAnswer((_) async => 'access_123');
      when(() => mockStorage.read(key: 'auth_refresh_token'))
          .thenAnswer((_) async => 'refresh_456');

      await tokenStorage.writeTokens(
        accessToken: 'access_123',
        refreshToken: 'refresh_456',
      );

      expect(await tokenStorage.readAccessToken(), equals('access_123'));
      expect(await tokenStorage.readRefreshToken(), equals('refresh_456'));
      expect(await tokenStorage.readToken(), equals('access_123'));
    });

    test('clearTokens deletes both stored keys', () async {
      when(() => mockStorage.delete(key: 'auth_session_token'))
          .thenAnswer((_) async {});
      when(() => mockStorage.delete(key: 'auth_refresh_token'))
          .thenAnswer((_) async {});

      await tokenStorage.clearTokens();

      verify(() => mockStorage.delete(key: 'auth_session_token')).called(1);
      verify(() => mockStorage.delete(key: 'auth_refresh_token')).called(1);
    });
  });
}
