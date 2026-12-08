import 'package:flutter_test/flutter_test.dart';
import 'package:st_flutter/core/security/location_security_service.dart';

void main() {
  group('LocationSecurityService', () {
    test('rejects mocked GPS locations', () {
      expect(
        () => LocationSecurityService.validatePositionSample(
          latitude: -6.8898,
          longitude: 107.5412,
          accuracy: 12.0,
          isMocked: true,
        ),
        throwsA(isA<LocationSecurityException>()),
      );
    });

    test('rejects out-of-range coordinates or excessive inaccuracy', () {
      expect(
        () => LocationSecurityService.validatePositionSample(
          latitude: 120.0,
          longitude: 107.5412,
          accuracy: 10.0,
          isMocked: false,
        ),
        throwsA(isA<LocationSecurityException>()),
      );
      expect(
        () => LocationSecurityService.validatePositionSample(
          latitude: -6.8898,
          longitude: 107.5412,
          accuracy: 900.0,
          isMocked: false,
        ),
        throwsA(isA<LocationSecurityException>()),
      );
    });

    test('accepts valid non-mock GPS sample and evaluates geofence accurately', () {
      final VerifiedPosition pos = LocationSecurityService.validatePositionSample(
        latitude: -6.8898,
        longitude: 107.5412,
        accuracy: 15.0,
        isMocked: false,
      );
      expect(pos.latitude, -6.8898);
      expect(
        LocationSecurityService.isWithinGeofence(
          currentLat: -6.8898,
          currentLon: 107.5412,
          targetLat: -6.8899,
          targetLon: 107.5412,
          radiusMeters: 50,
        ),
        isTrue,
      );
      expect(
        LocationSecurityService.isWithinGeofence(
          currentLat: -6.8898,
          currentLon: 107.5412,
          targetLat: -6.9500,
          targetLon: 107.6000,
          radiusMeters: 100,
        ),
        isFalse,
      );
    });
  });
}
