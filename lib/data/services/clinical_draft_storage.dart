import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/services/crypto_isolate_service.dart';

/// Abstraction to persist clinical encounter and booking drafts in progress
/// in encrypted local storage (Android KeyStore / iOS Keychain).
abstract interface class ClinicalDraftStorage {
  Future<void> saveDraft(String key, String jsonContent);
  Future<String?> loadDraft(String key);
  Future<void> clearDraft(String key);
  Future<void> clearAllDrafts();
}

/// Implementation backed by [FlutterSecureStorage] with background Isolate encryption.
class SecureClinicalDraftStorage implements ClinicalDraftStorage {
  SecureClinicalDraftStorage({
    FlutterSecureStorage? storage,
    CryptoIsolateService? cryptoService,
  }) : _storage = storage ?? const FlutterSecureStorage(),
       _cryptoService =
           cryptoService ??
           CryptoIsolateService(
             secureStorage: storage ?? const FlutterSecureStorage(),
           );

  static const String _prefix = 'draft_vitalis_';
  final FlutterSecureStorage _storage;
  final CryptoIsolateService _cryptoService;

  @override
  Future<void> saveDraft(String key, String jsonContent) async {
    final encrypted = await _cryptoService.encrypt(jsonContent);
    await _storage.write(key: '$_prefix$key', value: encrypted);
  }

  @override
  Future<String?> loadDraft(String key) async {
    final raw = await _storage.read(key: '$_prefix$key');
    if (raw == null) return null;
    return await _cryptoService.decrypt(raw);
  }

  @override
  Future<void> clearDraft(String key) => _storage.delete(key: '$_prefix$key');

  @override
  Future<void> clearAllDrafts() async {
    final all = await _storage.readAll();
    for (final k in all.keys) {
      if (k.startsWith(_prefix)) {
        await _storage.delete(key: k);
      }
    }
  }
}

/// In-memory implementation for unit tests.
class InMemoryClinicalDraftStorage implements ClinicalDraftStorage {
  final Map<String, String> _storage = {};

  @override
  Future<void> saveDraft(String key, String jsonContent) async {
    _storage[key] = jsonContent;
  }

  @override
  Future<String?> loadDraft(String key) async => _storage[key];

  @override
  Future<void> clearDraft(String key) async {
    _storage.remove(key);
  }

  @override
  Future<void> clearAllDrafts() async {
    _storage.clear();
  }
}
