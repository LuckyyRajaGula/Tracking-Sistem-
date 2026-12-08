import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import '../config/app_config.dart';

/// Enforces strict TLS verification and optional SHA-256 certificate pinning.
class TlsPinningAdapter {
  TlsPinningAdapter._();

  static HttpClientAdapter createAdapter({
    Set<String>? sha256Pins,
    bool? enforceHttpsOnly,
  }) {
    final Set<String> pins = sha256Pins ?? AppConfig.tlsCertSha256Pins;
    final bool strictPins = pins.isNotEmpty;
    final bool requireTls = enforceHttpsOnly ?? !AppConfig.allowInsecureDevHttp;

    return IOHttpClientAdapter(
      createHttpClient: () {
        final HttpClient client = HttpClient(context: SecurityContext.defaultContext);
        client.connectionTimeout = const Duration(seconds: 15);
        client.badCertificateCallback = (X509Certificate cert, String host, int port) {
          // Never bypass untrusted/expired/self-signed CAs.
          return false;
        };
        return client;
      },
      validateCertificate: (X509Certificate? cert, String host, int port) {
        if (!requireTls && (host == '10.0.2.2' || host == '127.0.0.1' || host == 'localhost')) {
          return true;
        }
        if (cert == null) return false;
        if (!strictPins) return true;
        final String certHash = sha256.convert(cert.der).toString().toLowerCase();
        return pins.contains(certHash);
      },
    );
  }
}
