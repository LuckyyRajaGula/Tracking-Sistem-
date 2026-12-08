/// Redacts sensitive credentials, PII, and base64 image payloads before logging.
class LogRedactor {
  LogRedactor._();

  static const Set<String> _sensitiveKeys = <String>{
    'authorization',
    'cookie',
    'set-cookie',
    'password',
    'token',
    'accesstoken',
    'refreshtoken',
    'secret',
    'taxnumber',
    'nik',
    'npwp',
    'signaturedataurl',
    'photourl',
    'taxdocumenturl',
  };

  static Object? redactValue(Object? value, {String? keyHint}) {
    if (keyHint != null && _sensitiveKeys.contains(keyHint.toLowerCase())) {
      return '[REDACTED]';
    }
    if (value is Map) {
      final Map<String, Object?> sanitized = <String, Object?>{};
      for (final MapEntry<Object?, Object?> entry in value.entries) {
        final String k = entry.key?.toString() ?? '';
        sanitized[k] = redactValue(entry.value, keyHint: k);
      }
      return sanitized;
    }
    if (value is List) {
      return value.map((Object? item) => redactValue(item)).toList();
    }
    if (value is String) {
      return redactString(value);
    }
    return value;
  }

  static String redactString(String input) {
    if (input.startsWith('data:image/')) {
      return '[REDACTED_IMAGE_DATA_URI]';
    }
    return input.replaceAllMapped(
      RegExp(r'Bearer\s+[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+\.[A-Za-z0-9\-_]+', caseSensitive: false),
      (_) => 'Bearer [REDACTED_JWT]',
    );
  }
}
