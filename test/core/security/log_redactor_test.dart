import 'package:flutter_test/flutter_test.dart';
import 'package:st_flutter/core/security/log_redactor.dart';

void main() {
  group('LogRedactor', () {
    test('redacts sensitive map keys and inline Bearer JWTs', () {
      final Object? redacted = LogRedactor.redactValue(<String, Object?>{
        'authorization': 'Bearer eyJhbGciOi.eyJpZCI6MX0.signature123',
        'password': 'SuperSecretPassword!',
        'taxNumber': '3217012345678901',
        'photoUrl': 'data:image/jpeg;base64,/9j/4AAQSkZJRg==',
        'notes': 'Header Bearer aaa.bbb.ccc dikirim',
        'outletName': 'Toko Berkah',
      });

      final Map<String, Object?> map = redacted! as Map<String, Object?>;
      expect(map['authorization'], '[REDACTED]');
      expect(map['password'], '[REDACTED]');
      expect(map['taxNumber'], '[REDACTED]');
      expect(map['photoUrl'], '[REDACTED]');
      expect(map['notes'], 'Header Bearer [REDACTED_JWT] dikirim');
      expect(map['outletName'], 'Toko Berkah');
    });

    test('redacts raw data URI strings', () {
      expect(
        LogRedactor.redactString('data:image/png;base64,iVBORw0KGgo='),
        '[REDACTED_IMAGE_DATA_URI]',
      );
    });
  });
}
