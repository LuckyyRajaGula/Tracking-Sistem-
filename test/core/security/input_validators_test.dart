import 'package:flutter_test/flutter_test.dart';
import 'package:st_flutter/core/security/input_validators.dart';

void main() {
  group('InputValidators', () {
    test('validates email format', () {
      expect(InputValidators.validateEmail(''), isNotNull);
      expect(InputValidators.validateEmail('not-an-email'), isNotNull);
      expect(InputValidators.validateEmail('sales@sinaranugrah.id'), isNull);
    });

    test('validates Indonesian phone numbers', () {
      expect(InputValidators.validateIndonesianPhone('081234567890'), isNull);
      expect(InputValidators.validateIndonesianPhone('+62812-3456-7890'), isNull);
      expect(InputValidators.validateIndonesianPhone('12345'), isNotNull);
    });

    test('validates NIK (NON_PKP) and NPWP (PKP)', () {
      expect(InputValidators.validateIndonesianTaxNumber('NON_PKP', '3217012345678901'), isNull);
      expect(InputValidators.validateIndonesianTaxNumber('NON_PKP', '12345'), isNotNull);
      expect(InputValidators.validateIndonesianTaxNumber('PKP', '01.234.567.8-901.000'), isNull);
      expect(InputValidators.validateIndonesianTaxNumber('PKP', 'abc'), isNotNull);
    });

    test('sanitizes control characters and enforces maxLength', () {
      final String sanitized = InputValidators.sanitizeText('  Toko\x00 Maju\x07 Jaya  ', maxLength: 9);
      expect(sanitized, 'Toko Maju');
    });

    test('restricts external map URLs strictly to HTTPS Google Maps', () {
      final Uri? valid = InputValidators.buildGoogleMapsDirectionsUri(-6.89, 107.53);
      expect(valid, isNotNull);
      expect(InputValidators.isAllowedExternalMapUrl(valid!), isTrue);

      expect(
        InputValidators.isAllowedExternalMapUrl(Uri.parse('http://www.google.com/maps')),
        isFalse,
      );
      expect(
        InputValidators.isAllowedExternalMapUrl(Uri.parse('javascript:alert(1)')),
        isFalse,
      );
      expect(
        InputValidators.isAllowedExternalMapUrl(Uri.parse('https://evil.example.com/maps')),
        isFalse,
      );
    });
  });
}
