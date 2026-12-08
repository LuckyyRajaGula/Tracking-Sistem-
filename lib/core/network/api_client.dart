import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../config/app_config.dart';
import '../security/device_integrity_service.dart';
import '../security/location_security_service.dart';
import '../security/secure_storage_service.dart';
import '../security/tls_pinning_adapter.dart';
import 'auth_interceptor.dart';

final Provider<SecureStorageService> secureStorageProvider = Provider<SecureStorageService>(
  (Ref ref) => SecureStorageService(),
);

final Provider<LocationSecurityService> locationSecurityProvider = Provider<LocationSecurityService>(
  (Ref ref) => const LocationSecurityService(),
);

final Provider<DeviceIntegrityService> deviceIntegrityProvider = Provider<DeviceIntegrityService>(
  (Ref ref) => const DeviceIntegrityService(),
);

class SessionExpiryHub {
  SessionExpiredCallback? onSessionExpired;
}

final Provider<SessionExpiryHub> sessionExpiryHubProvider = Provider<SessionExpiryHub>(
  (Ref ref) => SessionExpiryHub(),
);

final Provider<Dio> _refreshDioProvider = Provider<Dio>((Ref ref) {
  final BaseOptions options = BaseOptions(
    baseUrl: AppConfig.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    sendTimeout: const Duration(seconds: 30),
    contentType: 'application/json',
    responseType: ResponseType.json,
  );
  final Dio refreshDio = Dio(options);
  refreshDio.httpClientAdapter = TlsPinningAdapter.createAdapter();
  return refreshDio;
});

final Provider<AuthInterceptor> authInterceptorProvider = Provider<AuthInterceptor>((Ref ref) {
  final SecureStorageService storage = ref.watch(secureStorageProvider);
  final Dio refreshDio = ref.watch(_refreshDioProvider);
  return AuthInterceptor(
    storage: storage,
    refreshDio: refreshDio,
    onSessionExpired: () async {
      final SessionExpiredCallback? cb = ref.read(sessionExpiryHubProvider).onSessionExpired;
      if (cb != null) {
        await cb();
      }
    },
  );
});

final Provider<Dio> apiClientProvider = Provider<Dio>((Ref ref) {
  final AuthInterceptor authInterceptor = ref.watch(authInterceptorProvider);
  final BaseOptions options = BaseOptions(
    baseUrl: AppConfig.apiBaseUrl,
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 30),
    sendTimeout: const Duration(seconds: 30),
    contentType: 'application/json',
    responseType: ResponseType.json,
  );

  final Dio dio = Dio(options);
  dio.httpClientAdapter = TlsPinningAdapter.createAdapter();
  dio.interceptors.add(authInterceptor);
  if (kDebugMode) {
    dio.interceptors.add(RedactingDebugLogInterceptor());
  }

  return dio;
});
