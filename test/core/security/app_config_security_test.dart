import 'package:flutter_test/flutter_test.dart';
import 'package:st_flutter/core/config/app_config.dart';

void main() {
  group('AppConfig Security Enforcement', () {
    test('rejects non-HTTPS URL in release mode', () {
      expect(
        () => AppConfig.resolveApiBaseUrl(
          rawUrl: 'http://api.sinaranugrah.co.id/api/v1',
          isReleaseMode: true,
          allowDebugHttp: true,
        ),
        throwsA(isA<SecurityConfigurationException>()),
      );
    });

    test('rejects non-local HTTP URL even in debug mode', () {
      expect(
        () => AppConfig.resolveApiBaseUrl(
          rawUrl: 'http://192.168.1.50:5000/api/v1',
          isReleaseMode: false,
          allowDebugHttp: true,
        ),
        throwsA(isA<SecurityConfigurationException>()),
      );
    });

    test('allows local emulator HTTP only when debug and explicitly enabled', () {
      final String url = AppConfig.resolveApiBaseUrl(
        rawUrl: 'http://10.0.2.2:5000/api/v1/',
        isReleaseMode: false,
        allowDebugHttp: true,
      );
      expect(url, 'http://10.0.2.2:5000/api/v1');
    });

    test('parses valid 64-char SHA-256 certificate pins only', () {
      const String validPin =
          'AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99:AA:BB:CC:DD:EE:FF:00:11:22:33:44:55:66:77:88:99';
      final Set<String> pins = AppConfig.parsePins('$validPin, invalid-short-pin');
      expect(pins.length, 1);
      expect(pins.first.length, 64);
    });
  });
}
