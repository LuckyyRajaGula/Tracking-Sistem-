import 'package:flutter/foundation.dart';

/// Immutable compile-time configuration injected via `--dart-define`.
/// Never hardcode production secrets, API keys, or tokens in source code.
class AppConfig {
  AppConfig._();

  static const String _rawApiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: '',
  );

  static const bool allowInsecureDevHttp = bool.fromEnvironment(
    'ALLOW_INSECURE_DEV_HTTP',
    defaultValue: false,
  );

  static const String _rawTlsPins = String.fromEnvironment(
    'TLS_CERT_SHA256_PINS',
    defaultValue: '',
  );

  static const int idleTimeoutMinutes = int.fromEnvironment(
    'IDLE_TIMEOUT_MINUTES',
    defaultValue: 15,
  );

  static const bool strictDeviceIntegrity = bool.fromEnvironment(
    'STRICT_DEVICE_INTEGRITY',
    defaultValue: kReleaseMode,
  );

  static const String defaultReleaseBaseUrl = 'https://api.sinaranugrah.local/api/v1';
  static const String defaultDebugBaseUrl = 'http://10.0.2.2:5000/api/v1';

  static String get apiBaseUrl => resolveApiBaseUrl(
        rawUrl: _rawApiBaseUrl,
        isReleaseMode: kReleaseMode,
        allowDebugHttp: allowInsecureDevHttp,
      );

  static Duration get idleTimeout => Duration(minutes: idleTimeoutMinutes.clamp(1, 120));

  /// Normalized lowercase SHA-256 hex certificate pins (64 chars each).
  static Set<String> get tlsCertSha256Pins => parsePins(_rawTlsPins);

  static Set<String> parsePins(String raw) {
    if (raw.trim().isEmpty) return const <String>{};
    return raw
        .split(',')
        .map((String e) => e.trim().replaceAll(':', '').toLowerCase())
        .where((String e) => RegExp(r'^[0-9a-f]{64}$').hasMatch(e))
        .toSet();
  }

  static String resolveApiBaseUrl({
    required String rawUrl,
    required bool isReleaseMode,
    required bool allowDebugHttp,
  }) {
    final String candidate = rawUrl.trim().isNotEmpty
        ? rawUrl.trim()
        : (isReleaseMode
            ? defaultReleaseBaseUrl
            : (allowDebugHttp ? defaultDebugBaseUrl : defaultReleaseBaseUrl));

    final Uri? uri = Uri.tryParse(candidate);
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw const SecurityConfigurationException(
        'Konfigurasi API_BASE_URL tidak valid.',
      );
    }

    final String scheme = uri.scheme.toLowerCase();
    if (isReleaseMode && scheme != 'https') {
      throw const SecurityConfigurationException(
        'Mode rilis wajib menggunakan protokol HTTPS untuk API_BASE_URL.',
      );
    }
    if (!isReleaseMode && scheme != 'https') {
      final bool isLocalLoopback =
          uri.host == '10.0.2.2' || uri.host == '127.0.0.1' || uri.host == 'localhost';
      if (!(allowDebugHttp && isLocalLoopback && scheme == 'http')) {
        throw const SecurityConfigurationException(
          'HTTP tidak diizinkan kecuali localhost/10.0.2.2 dengan ALLOW_INSECURE_DEV_HTTP=true pada mode debug.',
        );
      }
    }

    return candidate.endsWith('/') ? candidate.substring(0, candidate.length - 1) : candidate;
  }

  static void validateRuntimeSecurity() {
    // Triggers validation on startup so misconfigured release builds fail closed.
    apiBaseUrl;
  }
}

class SecurityConfigurationException implements Exception {
  const SecurityConfigurationException(this.message);

  final String message;

  @override
  String toString() => 'SecurityConfigurationException: $message';
}
