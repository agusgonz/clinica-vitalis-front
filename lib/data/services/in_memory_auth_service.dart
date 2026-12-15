import '../network/exceptions/api_exception.dart';
import 'http_auth_service.dart';

/// Stateless-interface in-memory implementation of [IAuthService] for offline
/// mock mode (`USE_MOCK_API=true`).
class InMemoryAuthService implements IAuthService {
  InMemoryAuthService({Duration? simulatedDelay})
    : _simulatedDelay = simulatedDelay ?? const Duration(milliseconds: 200);

  final Duration _simulatedDelay;
  String? _activeUserId;

  static final List<Map<String, dynamic>> _users = [
    {
      'id': 'usr_pac_123',
      'profileId': 'pac_123',
      'profileModel': 'Patient',
      'email': 'maria.gonzalez@email.com',
      'password': 'Password123!',
      'role': 'patient',
      'profile': {
        '_id': 'pac_123',
        'userId': 'usr_pac_123',
        'dni': '34567890',
        'firstName': 'María',
        'lastName': 'González',
        'birthDate': '1990-05-14',
        'gender': 'F',
        'phone': '+54 261 555-0142',
        'address': 'Av. San Martín 1250, Mendoza',
      },
    },
    {
      'id': 'usr_adm_001',
      'profileId': null,
      'profileModel': null,
      'email': 'admin@vitalis.com',
      'password': 'Admin1234!',
      'role': 'admin',
      'profile': null,
    },
    {
      'id': 'usr_prac_001',
      'profileId': 'doc_1',
      'profileModel': 'Practitioner',
      'email': 'carlos.mendoza@vitalis.com',
      'password': 'Password123!',
      'role': 'practitioner',
      'profile': {
        '_id': 'doc_1',
        'userId': 'usr_prac_001',
        'licenseNumber': 'MP-10421',
        'firstName': 'Carlos',
        'lastName': 'Mendoza',
        'specialties': ['Cardiología'],
        'isActive': true,
      },
    },
    {
      'id': 'usr_prac_002',
      'profileId': 'doc_2',
      'profileModel': 'Practitioner',
      'email': 'laura.fernandez@vitalis.com',
      'password': 'Password123!',
      'role': 'practitioner',
      'profile': {
        '_id': 'doc_2',
        'userId': 'usr_prac_002',
        'licenseNumber': 'MP-10875',
        'firstName': 'Laura',
        'lastName': 'Fernández',
        'specialties': ['Medicina General'],
        'isActive': true,
      },
    },
  ];

  @override
  Future<Map<String, dynamic>> login({
    required String email,
    required String password,
  }) async {
    await Future.delayed(_simulatedDelay);

    final normalizedEmail = email.trim().toLowerCase();
    final user = _users.cast<Map<String, dynamic>?>().firstWhere(
      (u) => u!['email'] == normalizedEmail,
      orElse: () => null,
    );

    if (user == null || user['password'] != password) {
      throw const AuthException(
        'Invalid email or password.',
        code: 'INVALID_CREDENTIALS',
      );
    }

    final id = user['id'] as String;
    final role = user['role'] as String;
    _activeUserId = id;
    return {
      'user': {
        'id': id,
        'email': user['email'],
        'role': role,
        'profileId': user['profileId'],
        'profileModel': user['profileModel'],
      },
      'tokens': {
        'accessToken': 'mock.access.$id.$role',
        'refreshToken': 'mock.refresh.$id.$role',
      },
    };
  }

  @override
  Future<Map<String, dynamic>> register({
    required String email,
    required String password,
    required String dni,
    required String firstName,
    required String lastName,
    required String birthDate,
    required String gender,
    String? phone,
    String? address,
  }) async {
    await Future.delayed(_simulatedDelay);

    final normalizedEmail = email.trim().toLowerCase();
    final cleanDni = dni.replaceAll(RegExp(r'[^0-9]'), '');

    final duplicate = _users.any((u) {
      if (u['email'] == normalizedEmail) return true;
      final profile = u['profile'];
      return profile is Map && profile['dni'] == cleanDni;
    });
    if (duplicate) {
      throw const AuthException(
        'A patient with that email or DNI is already registered.',
        code: 'CONFLICT',
      );
    }

    final suffix = DateTime.now().millisecondsSinceEpoch;
    final userId = 'usr_pac_$suffix';
    final profileId = 'pac_$suffix';
    final newUser = {
      'id': userId,
      'profileId': profileId,
      'profileModel': 'Patient',
      'email': normalizedEmail,
      'password': password,
      'role': 'patient',
      'profile': {
        '_id': profileId,
        'userId': userId,
        'dni': cleanDni,
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        'birthDate': birthDate.trim(),
        'gender': gender.trim(),
        if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
        if (address != null && address.trim().isNotEmpty)
          'address': address.trim(),
      },
    };
    _users.add(newUser);
    _activeUserId = userId;

    return {
      'user': {
        'id': userId,
        'email': normalizedEmail,
        'role': 'patient',
        'profileId': profileId,
        'profileModel': 'Patient',
      },
      'tokens': {
        'accessToken': 'mock.access.$userId.patient',
        'refreshToken': 'mock.refresh.$userId.patient',
      },
    };
  }

  @override
  Future<Map<String, dynamic>> refreshTokens({
    required String refreshToken,
  }) async {
    await Future.delayed(_simulatedDelay);
    final parts = refreshToken.split('.');
    if (parts.length < 4 || parts[0] != 'mock' || parts[1] != 'refresh') {
      throw const AuthException(
        'Invalid or expired refresh token.',
        code: 'INVALID_CREDENTIALS',
      );
    }
    final userId = parts[2];
    final role = parts[3];
    _activeUserId = userId;
    return {
      'accessToken': 'mock.access.$userId.$role',
      'refreshToken': 'mock.refresh.$userId.$role',
    };
  }

  @override
  Future<Map<String, dynamic>> getCurrentUser() async {
    await Future.delayed(_simulatedDelay);
    final selected = _users.firstWhere(
      (u) => u['id'] == _activeUserId,
      orElse: () => _users.first,
    );
    final user = Map<String, dynamic>.from(selected);
    user.remove('password');
    return user;
  }

  @override
  Future<void> logout({String? refreshToken}) async {
    await Future.delayed(_simulatedDelay);
    _activeUserId = null;
  }
}
