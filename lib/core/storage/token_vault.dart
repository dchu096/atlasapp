import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../config/atlas_env.dart';
import '../../core/utils/json.dart';

class StoredToken {
  const StoredToken({required this.value, this.expiresAt});

  final String value;
  final DateTime? expiresAt;

  /// True when the token is gone, or close enough to gone that the app should
  /// reauthenticate before spending a request on it.
  bool isExpired([DateTime? now]) {
    final expiry = expiresAt;
    if (expiry == null) return false;
    final reference = now ?? DateTime.now().toUtc();
    return !expiry.isAfter(reference.add(AtlasEnv.expirySafetyMargin));
  }
}

/// The only place a bearer token is persisted. Uses the KeyStore-backed
/// secure store; never SharedPreferences, never a plaintext file, never a log.
class TokenVault {
  TokenVault({FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  static const String tokenKey = 'atlas.token';
  static const String expiryKey = 'atlas.token.expires_at';

  final FlutterSecureStorage _storage;

  Future<StoredToken?> read() async {
    final value = await _storage.read(key: tokenKey);
    if (value == null || value.isEmpty) return null;
    return StoredToken(
      value: value,
      expiresAt: asDate(await _storage.read(key: expiryKey)),
    );
  }

  Future<void> write(StoredToken token) async {
    await _storage.write(key: tokenKey, value: token.value);
    final expiry = token.expiresAt;
    if (expiry == null) {
      await _storage.delete(key: expiryKey);
    } else {
      await _storage.write(key: expiryKey, value: expiry.toIso8601String());
    }
  }

  Future<void> clear() async {
    await _storage.delete(key: tokenKey);
    await _storage.delete(key: expiryKey);
  }
}
