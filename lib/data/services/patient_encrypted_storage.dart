import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/services/crypto_isolate_service.dart';
import '../../core/time/clock.dart';
import '../../domain/models/appointment.dart';
import '../../domain/models/medical_document.dart';

/// Contract for encrypted local storage (AES-256) of patient data on the device.
///
/// Allows securely storing and retrieving appointments and clinical prescriptions,
/// ensuring offline resilience and availability without exposing medical info in plain text.
abstract interface class PatientEncryptedStorage {
  /// Encrypts with AES-256 and persists scheduled patient appointments.
  Future<void> saveAppointments(List<Appointment> appointments);

  /// Loads and decrypts locally stored appointments.
  Future<List<Appointment>?> loadAppointments();

  /// Deletes encrypted appointments from local storage.
  Future<void> clearAppointments();

  /// Encrypts with AES-256 and persists patient prescriptions and medical documents.
  Future<void> savePrescriptions(List<MedicalDocument> documents);

  /// Loads and decrypts locally stored prescriptions and medical documents.
  Future<List<MedicalDocument>?> loadPrescriptions();

  /// Deletes encrypted prescriptions from local storage.
  Future<void> clearPrescriptions();

  /// Saves the timestamp of the last synchronization for a given domain.
  Future<void> saveLastSync(String domain, DateTime timestamp);

  /// Retrieves the timestamp of the last synchronization for a given domain.
  Future<DateTime?> loadLastSync(String domain);

  /// Purges all appointments, prescriptions, and sync timestamps (used on logout).
  Future<void> clearAll();
}

/// Production implementation backed by [FlutterSecureStorage] and [CryptoIsolateService] (AES-256).
class SecurePatientEncryptedStorage implements PatientEncryptedStorage {
  SecurePatientEncryptedStorage({
    FlutterSecureStorage? storage,
    CryptoIsolateService? cryptoService,
    Clock clock = Clock.system,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _cryptoService =
           cryptoService ??
           CryptoIsolateService(
             secureStorage: storage ?? const FlutterSecureStorage(),
           ),
       _clock = clock;

  static const String _keyAppointments = 'vitalis_enc_patient_appointments';
  static const String _keyPrescriptions = 'vitalis_enc_patient_prescriptions';
  static const String _prefixSync = 'vitalis_sync_';

  final FlutterSecureStorage _storage;
  final CryptoIsolateService _cryptoService;
  final Clock _clock;

  @override
  Future<void> saveAppointments(List<Appointment> appointments) async {
    final jsonList = appointments.map((a) => a.toJson()).toList();
    final jsonString = jsonEncode(jsonList);
    final encrypted = await _cryptoService.encrypt(jsonString);
    await _storage.write(key: _keyAppointments, value: encrypted);
    await saveLastSync('appointments', _clock.now());
  }

  @override
  Future<List<Appointment>?> loadAppointments() async {
    final raw = await _storage.read(key: _keyAppointments);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decrypted = await _cryptoService.decrypt(raw);
      if (decrypted.isEmpty) return null;
      final decoded = jsonDecode(decrypted);
      if (decoded is List) {
        return decoded
            .map((item) => Appointment.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> clearAppointments() async {
    await _storage.delete(key: _keyAppointments);
  }

  @override
  Future<void> savePrescriptions(List<MedicalDocument> documents) async {
    final jsonList = documents.map((d) => d.toJson()).toList();
    final jsonString = jsonEncode(jsonList);
    final encrypted = await _cryptoService.encrypt(jsonString);
    await _storage.write(key: _keyPrescriptions, value: encrypted);
    await saveLastSync('prescriptions', _clock.now());
  }

  @override
  Future<List<MedicalDocument>?> loadPrescriptions() async {
    final raw = await _storage.read(key: _keyPrescriptions);
    if (raw == null || raw.isEmpty) return null;

    try {
      final decrypted = await _cryptoService.decrypt(raw);
      if (decrypted.isEmpty) return null;
      final decoded = jsonDecode(decrypted);
      if (decoded is List) {
        return decoded
            .map(
              (item) => MedicalDocument.fromJson(item as Map<String, dynamic>),
            )
            .toList();
      }
    } catch (_) {}
    return null;
  }

  @override
  Future<void> clearPrescriptions() async {
    await _storage.delete(key: _keyPrescriptions);
  }

  @override
  Future<void> saveLastSync(String domain, DateTime timestamp) async {
    await _storage.write(
      key: '$_prefixSync$domain',
      value: timestamp.toIso8601String(),
    );
  }

  @override
  Future<DateTime?> loadLastSync(String domain) async {
    final raw = await _storage.read(key: '$_prefixSync$domain');
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  @override
  Future<void> clearAll() async {
    await clearAppointments();
    await clearPrescriptions();
    final all = await _storage.readAll();
    for (final key in all.keys) {
      if (key.startsWith(_prefixSync)) {
        await _storage.delete(key: key);
      }
    }
  }
}

/// In-memory implementation for deterministic unit tests.
class InMemoryPatientEncryptedStorage implements PatientEncryptedStorage {
  InMemoryPatientEncryptedStorage({Clock clock = Clock.system})
    : _clock = clock;

  final Clock _clock;
  final Map<String, String> _storage = {};
  final Map<String, DateTime> _syncTimes = {};

  @override
  Future<void> saveAppointments(List<Appointment> appointments) async {
    _storage['appointments'] = jsonEncode(
      appointments.map((a) => a.toJson()).toList(),
    );
    _syncTimes['appointments'] = _clock.now();
  }

  @override
  Future<List<Appointment>?> loadAppointments() async {
    final raw = _storage['appointments'];
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as List;
    return decoded
        .map((e) => Appointment.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> clearAppointments() async {
    _storage.remove('appointments');
  }

  @override
  Future<void> savePrescriptions(List<MedicalDocument> documents) async {
    _storage['prescriptions'] = jsonEncode(
      documents.map((d) => d.toJson()).toList(),
    );
    _syncTimes['prescriptions'] = _clock.now();
  }

  @override
  Future<List<MedicalDocument>?> loadPrescriptions() async {
    final raw = _storage['prescriptions'];
    if (raw == null) return null;
    final decoded = jsonDecode(raw) as List;
    return decoded
        .map((e) => MedicalDocument.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<void> clearPrescriptions() async {
    _storage.remove('prescriptions');
  }

  @override
  Future<void> saveLastSync(String domain, DateTime timestamp) async {
    _syncTimes[domain] = timestamp;
  }

  @override
  Future<DateTime?> loadLastSync(String domain) async => _syncTimes[domain];

  @override
  Future<void> clearAll() async {
    _storage.clear();
    _syncTimes.clear();
  }
}
