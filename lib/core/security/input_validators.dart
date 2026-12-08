/// Input validators & sanitizers mirrored from backend Zod and `shared/indonesia-identity.mjs`.
class InputValidators {
  InputValidators._();

  static final RegExp _emailRegex = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');
  static final RegExp _nikRegex = RegExp(r'^\d{16}$');
  static final RegExp _npwpRegex = RegExp(r'^(?:\d{15,16}|\d{2}\.\d{3}\.\d{3}\.\d-\d{3}\.\d{3})$');
  static final RegExp _phoneRegex = RegExp(r'^(?:\+62|62|0)[2-9]\d{7,12}$');
  static final RegExp _uuidRegex = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    caseSensitive: false,
  );

  static String? validateEmail(String? raw) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) return 'Email wajib diisi';
    if (value.length > 160 || !_emailRegex.hasMatch(value)) {
      return 'Format email tidak valid';
    }
    return null;
  }

  static String? validatePassword(String? raw) {
    final String value = raw ?? '';
    if (value.isEmpty) return 'Password wajib diisi';
    if (value.length < 6) return 'Password minimal 6 karakter';
    if (value.length > 256) return 'Password terlalu panjang';
    return null;
  }

  static String? validateRequiredText(String? raw, String fieldLabel, {int minLength = 2, int maxLength = 500}) {
    final String value = sanitizeText(raw ?? '', maxLength: maxLength + 1);
    if (value.isEmpty) return '$fieldLabel wajib diisi';
    if (value.length < minLength) return '$fieldLabel minimal $minLength karakter';
    if (value.length > maxLength) return '$fieldLabel maksimal $maxLength karakter';
    return null;
  }

  static String normalizePhone(String raw) => raw.trim().replaceAll(RegExp(r'[\s-]'), '');

  static String? validateIndonesianPhone(String? raw, {bool required = false}) {
    final String normalized = normalizePhone(raw ?? '');
    if (normalized.isEmpty) {
      return required ? 'Nomor telepon wajib diisi' : null;
    }
    if (!_phoneRegex.hasMatch(normalized)) {
      return 'Nomor telepon harus format Indonesia yang valid (9–14 digit, diawali 08, 02x, atau +62).';
    }
    return null;
  }

  static String? validateIndonesianTaxNumber(String taxType, String? raw, {bool required = false}) {
    final String value = (raw ?? '').trim();
    if (value.isEmpty) {
      return required ? 'Nomor identitas pajak wajib diisi' : null;
    }
    if (taxType == 'PKP') {
      return _npwpRegex.hasMatch(value)
          ? null
          : 'Nomor NPWP harus 15 atau 16 digit angka (contoh: 01.234.567.8-901.000).';
    }
    return _nikRegex.hasMatch(value) ? null : 'NIK harus terdiri dari tepat 16 digit angka.';
  }

  static String? validatePositiveInt(String? raw, String fieldLabel, {int max = 100000}) {
    final String value = (raw ?? '').trim();
    final int? parsed = int.tryParse(value);
    if (parsed == null || parsed <= 0) return '$fieldLabel harus bilangan bulat lebih dari 0';
    if (parsed > max) return '$fieldLabel melebihi batas maksimum ($max)';
    return null;
  }

  static bool isValidUuid(String? raw) => raw != null && _uuidRegex.hasMatch(raw.trim());

  static bool areValidCoordinates(double? lat, double? lng) {
    if (lat == null || lng == null) return false;
    return lat.isFinite && lng.isFinite && lat >= -90 && lat <= 90 && lng >= -180 && lng <= 180;
  }

  /// Strips ASCII control characters (except newline/tab) and caps length.
  static String sanitizeText(String raw, {int maxLength = 2000}) {
    final String cleaned = raw.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F\x7F]'), '').trim();
    if (cleaned.length <= maxLength) return cleaned;
    return cleaned.substring(0, maxLength);
  }

  /// Strict URL allowlist for external map navigation (`url_launcher`) to prevent intent/scheme hijacking.
  static bool isAllowedExternalMapUrl(Uri uri) {
    if (uri.scheme.toLowerCase() != 'https') return false;
    final String host = uri.host.toLowerCase();
    return host == 'www.google.com' || host == 'maps.google.com';
  }

  static Uri? buildGoogleMapsDirectionsUri(double lat, double lng) {
    if (!areValidCoordinates(lat, lng)) return null;
    final Uri uri = Uri.https(
      'www.google.com',
      '/maps/dir/',
      <String, String>{
        'api': '1',
        'destination': '${lat.toStringAsFixed(6)},${lng.toStringAsFixed(6)}',
        'travelmode': 'driving',
      },
    );
    return isAllowedExternalMapUrl(uri) ? uri : null;
  }
}
