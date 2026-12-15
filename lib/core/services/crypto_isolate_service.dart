import 'dart:convert';
import 'dart:math';

import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Cryptographic payload transferred to the background isolate.
class _CryptoPayload {
  const _CryptoPayload({required this.data, required this.keyBytes});

  final String data;
  final Uint8List keyBytes;
}

/// Service that executes AES-256-CBC encryption and decryption in a background isolate.
///
/// Uses a unique 256-bit (32-byte) cryptographic key generated per device with
/// [Random.secure] and persisted exclusively in [FlutterSecureStorage].
class CryptoIsolateService {
  /// Creates a [CryptoIsolateService].
  ///
  /// [secureStorage] can be injected for testing; otherwise defaults to
  /// [FlutterSecureStorage].
  const CryptoIsolateService({
    FlutterSecureStorage? secureStorage,
    String keyStorageKey = defaultKeyStorageKey,
  }) : _secureStorage = secureStorage,
       _keyStorageKey = keyStorageKey;

  /// Storage key under which the device's base64-encoded 256-bit key is persisted.
  static const String defaultKeyStorageKey = 'vitalis_aes256_master_key';

  /// Required AES-256 key size in bytes.
  static const int keyLengthBytes = 32;

  final FlutterSecureStorage? _secureStorage;
  final String _keyStorageKey;

  FlutterSecureStorage get _effectiveStorage =>
      _secureStorage ?? const FlutterSecureStorage();

  /// Generates a cryptographically secure random 256-bit (32-byte) key.
  static Uint8List generateRandomKey256() {
    final random = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(keyLengthBytes, (_) => random.nextInt(256)),
    );
  }

  /// Retrieves the device's 32-byte AES-256 key from [FlutterSecureStorage],
  /// generating and persisting a new one if absent or invalid.
  Future<Uint8List> getOrCreateDeviceKey() async {
    final stored = await _effectiveStorage.read(key: _keyStorageKey);
    if (stored != null && stored.isNotEmpty) {
      try {
        final decoded = base64Decode(stored);
        if (decoded.length == keyLengthBytes) {
          return decoded;
        }
      } on FormatException {
        // Regenerate if stored key material is corrupted.
      }
    }

    final freshKey = generateRandomKey256();
    await _effectiveStorage.write(
      key: _keyStorageKey,
      value: base64Encode(freshKey),
    );
    return freshKey;
  }

  /// Deletes the persisted device key from [FlutterSecureStorage] (e.g. on logout).
  Future<void> clearDeviceKey() async {
    await _effectiveStorage.delete(key: _keyStorageKey);
  }

  /// Encrypts [plaintext] in an isolate using AES-256-CBC.
  ///
  /// When [keyBytes] is omitted, resolves or creates the device's 32-byte key
  /// from [FlutterSecureStorage] and passes it into the isolate.
  Future<String> encrypt(String plaintext, {Uint8List? keyBytes}) async {
    final resolvedKey =
        _validateExplicitKey(keyBytes) ?? await getOrCreateDeviceKey();
    final payload = _CryptoPayload(data: plaintext, keyBytes: resolvedKey);
    return compute(_encryptWorker, payload);
  }

  /// Decrypts [ciphertext] (`<base64(iv)>:<base64(cipher)>`) in an isolate.
  ///
  /// When [keyBytes] is omitted, resolves the device's 32-byte key from
  /// [FlutterSecureStorage] and passes it into the isolate.
  Future<String> decrypt(String ciphertext, {Uint8List? keyBytes}) async {
    final resolvedKey =
        _validateExplicitKey(keyBytes) ?? await getOrCreateDeviceKey();
    final payload = _CryptoPayload(data: ciphertext, keyBytes: resolvedKey);
    return compute(_decryptWorker, payload);
  }

  Uint8List? _validateExplicitKey(Uint8List? keyBytes) {
    if (keyBytes == null) {
      return null;
    }
    if (keyBytes.length != keyLengthBytes) {
      throw ArgumentError.value(
        keyBytes.length,
        'keyBytes',
        'AES-256 requires an exact $keyLengthBytes-byte key',
      );
    }
    return keyBytes;
  }
}

/// Top-level isolate worker performing AES-256-CBC encryption.
String _encryptWorker(_CryptoPayload payload) {
  final key = enc.Key(payload.keyBytes);
  final iv = enc.IV.fromSecureRandom(16);
  final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

  final encrypted = encrypter.encrypt(payload.data, iv: iv);
  return '${iv.base64}:${encrypted.base64}';
}

/// Top-level isolate worker performing AES-256-CBC decryption.
String _decryptWorker(_CryptoPayload payload) {
  final parts = payload.data.split(':');
  if (parts.length != 2) {
    throw const FormatException('Invalid AES encrypted text format');
  }
  final iv = enc.IV.fromBase64(parts[0]);
  final encrypted = enc.Encrypted.fromBase64(parts[1]);

  final key = enc.Key(payload.keyBytes);
  final encrypter = enc.Encrypter(enc.AES(key, mode: enc.AESMode.cbc));

  return encrypter.decrypt(encrypted, iv: iv);
}
