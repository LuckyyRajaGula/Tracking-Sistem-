import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';

class LocationSecurityException implements Exception {
  const LocationSecurityException(this.message);
  final String message;

  @override
  String toString() => message;
}

class VerifiedPosition {
  const VerifiedPosition({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.observedAt,
    required this.isMocked,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final DateTime observedAt;
  final bool isMocked;
}

/// Captures GPS coordinates with anti-mock-location and geofence verification.
class LocationSecurityService {
  const LocationSecurityService({
    this.maxAllowedAccuracyMeters = 250.0,
    this.rejectMockLocations = true,
  });

  final double maxAllowedAccuracyMeters;
  final bool rejectMockLocations;

  Future<VerifiedPosition> captureCurrentPosition() async {
    final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      throw const LocationSecurityException(
        'Layanan lokasi (GPS) perangkat belum aktif. Aktifkan GPS lalu coba kembali.',
      );
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationSecurityException(
        'Izin akses lokasi ditolak. Izin lokasi wajib untuk validasi presensi & rute.',
      );
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationSecurityException(
        'Izin lokasi diblokir permanen. Buka Pengaturan aplikasi untuk mengizinkan akses lokasi.',
      );
    }

    final Position pos = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );

    return validatePositionSample(
      latitude: pos.latitude,
      longitude: pos.longitude,
      accuracy: pos.accuracy,
      isMocked: pos.isMocked,
      observedAt: pos.timestamp,
      maxAllowedAccuracyMeters: maxAllowedAccuracyMeters,
      rejectMockLocations: rejectMockLocations,
    );
  }

  /// Pure validation helper (also directly unit-testable without platform channels).
  static VerifiedPosition validatePositionSample({
    required double latitude,
    required double longitude,
    required double accuracy,
    required bool isMocked,
    DateTime? observedAt,
    double maxAllowedAccuracyMeters = 250.0,
    bool rejectMockLocations = true,
  }) {
    if (rejectMockLocations && isMocked) {
      throw const LocationSecurityException(
        'Terdeteksi penggunaan Fake GPS / lokasi tiruan. Matikan aplikasi mock location untuk melanjutkan.',
      );
    }
    if (!latitude.isFinite || latitude < -90 || latitude > 90) {
      throw const LocationSecurityException('Koordinat latitude GPS tidak valid.');
    }
    if (!longitude.isFinite || longitude < -180 || longitude > 180) {
      throw const LocationSecurityException('Koordinat longitude GPS tidak valid.');
    }
    if (!accuracy.isFinite || accuracy < 0) {
      throw const LocationSecurityException('Nilai akurasi GPS tidak valid.');
    }
    if (accuracy > maxAllowedAccuracyMeters) {
      throw LocationSecurityException(
        'Akurasi GPS terlalu rendah (${accuracy.round()} m). Pindah ke area terbuka dan coba ulang.',
      );
    }
    return VerifiedPosition(
      latitude: latitude,
      longitude: longitude,
      accuracyMeters: accuracy,
      observedAt: (observedAt ?? DateTime.now()).toUtc(),
      isMocked: isMocked,
    );
  }

  /// Haversine ground distance in meters.
  static double calculateDistanceMeters({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    const double earthRadiusMeters = 6371000.0;
    final double dLat = _degToRad(lat2 - lat1);
    final double dLon = _degToRad(lon2 - lon1);
    final double a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final double c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static bool isWithinGeofence({
    required double currentLat,
    required double currentLon,
    required double targetLat,
    required double targetLon,
    required double radiusMeters,
  }) {
    final double dist = calculateDistanceMeters(
      lat1: currentLat,
      lon1: currentLon,
      lat2: targetLat,
      lon2: targetLon,
    );
    return dist <= radiusMeters;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
