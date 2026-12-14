import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

String randomHex(int bytes) {
  final r = Random.secure();
  return List.generate(bytes, (_) => r.nextInt(256))
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
}

/// Хранилище секретов (Keychain / Keystore): ключ БД, PIN, токены backend.
/// Банковские токены здесь НЕ хранятся — только на backend (NFR-10).
class SecureStore {
  final FlutterSecureStorage _s;
  SecureStore([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();

  static const kDbKey = 'db_key';
  static const kPinHash = 'pin_hash';
  static const kPinSalt = 'pin_salt';
  static const kApiUser = 'api_user';
  static const kApiPass = 'api_pass';
  static const kAccess = 'api_access';
  static const kRefresh = 'api_refresh';
  static const kLastSync = 'last_sync';
  static const kBankConnected = 'bank_connected';

  Future<String?> read(String key) => _s.read(key: key);
  Future<void> write(String key, String value) =>
      _s.write(key: key, value: value);
  Future<void> delete(String key) => _s.delete(key: key);

  /// Ключ шифрования SQLite (AES-256 через SQLCipher), создаётся один раз.
  Future<String> dbKey() async {
    var k = await read(kDbKey);
    if (k == null) {
      k = randomHex(32);
      await write(kDbKey, k);
    }
    return k;
  }

  String _hash(String pin, String salt) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();

  Future<bool> hasPin() async => (await read(kPinHash)) != null;

  Future<void> setPin(String pin) async {
    final salt = randomHex(16);
    await write(kPinSalt, salt);
    await write(kPinHash, _hash(pin, salt));
  }

  Future<bool> verifyPin(String pin) async {
    final salt = await read(kPinSalt);
    final hash = await read(kPinHash);
    if (salt == null || hash == null) return false;
    return _hash(pin, salt) == hash;
  }

  Future<DateTime?> lastSync() async {
    final v = await read(kLastSync);
    return v == null ? null : DateTime.tryParse(v);
  }

  Future<bool> bankConnected() async => (await read(kBankConnected)) == '1';
  Future<void> setBankConnected(bool v) =>
      v ? write(kBankConnected, '1') : delete(kBankConnected);
}
