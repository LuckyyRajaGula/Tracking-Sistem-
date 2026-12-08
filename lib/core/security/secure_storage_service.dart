import 'dart:convert';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../utils/json_helpers.dart';

/// Encrypted Keystore (Android) / Keychain (iOS) session storage.
/// Never stores JWTs or user PII in plain SharedPreferences or SQLite.
class SecureStorageService {
  SecureStorageService({FlutterSecureStorage? storage})
      : _storage = storage ??
            const FlutterSecureStorage(
              aOptions: AndroidOptions(
                encryptedSharedPreferences: true,
                resetOnError: true,
              ),
              iOptions: IOSOptions(
                accessibility: KeychainAccessibility.first_unlock_this_device,
              ),
            );

  final FlutterSecureStorage _storage;

  static const String _keyAccessToken = 'st_access_token';
  static const String _keyRefreshToken = 'st_refresh_token';
  static const String _keyUserJson = 'st_auth_user';
  static const String _keyLastActivityMs = 'st_last_activity_ms';

  Future<void> saveSession({
    required String accessToken,
    String? refreshToken,
    Map<String, Object?>? userMap,
  }) async {
    await _storage.write(key: _keyAccessToken, value: accessToken);
    if (refreshToken != null && refreshToken.isNotEmpty) {
      await _storage.write(key: _keyRefreshToken, value: refreshToken);
    }
    if (userMap != null) {
      await _storage.write(key: _keyUserJson, value: jsonEncode(userMap));
    }
    await touchLastActivity();
  }

  Future<String?> getAccessToken() => _storage.read(key: _keyAccessToken);

  Future<String?> getRefreshToken() => _storage.read(key: _keyRefreshToken);

  Future<void> updateAccessToken(String accessToken) =>
      _storage.write(key: _keyAccessToken, value: accessToken);

  Future<Map<String, Object?>?> getCachedUserMap() async {
    final String? raw = await _storage.read(key: _keyUserJson);
    if (raw == null || raw.isEmpty) return null;
    try {
      final Object? decoded = jsonDecode(raw);
      final Map<String, Object?> map = asJsonMap(decoded);
      return map.isEmpty ? null : map;
    } catch (_) {
      await _storage.delete(key: _keyUserJson);
      return null;
    }
  }

  Future<void> touchLastActivity() async {
    await _storage.write(
      key: _keyLastActivityMs,
      value: DateTime.now().millisecondsSinceEpoch.toString(),
    );
  }

  Future<DateTime?> getLastActivity() async {
    final String? raw = await _storage.read(key: _keyLastActivityMs);
    final int? epochMs = raw == null ? null : int.tryParse(raw);
    if (epochMs == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(epochMs);
  }

  Future<void> clearAllSessionData() async {
    await Future.wait(<Future<void>>[
      _storage.delete(key: _keyAccessToken),
      _storage.delete(key: _keyRefreshToken),
      _storage.delete(key: _keyUserJson),
      _storage.delete(key: _keyLastActivityMs),
    ]);
  }
}
