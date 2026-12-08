import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/config/app_config.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/security/device_integrity_service.dart';
import '../../../core/security/secure_storage_service.dart';
import '../data/auth_repository.dart';
import '../domain/auth_user.dart';

enum AuthStatus { initial, loading, authenticated, unauthenticated, expired }

class AuthState {
  const AuthState({
    required this.status,
    this.user,
    this.errorMessage,
    this.failedAttempts = 0,
    this.lockoutUntil,
    this.deviceCompromised = false,
  });

  const AuthState.initial()
      : status = AuthStatus.initial,
        user = null,
        errorMessage = null,
        failedAttempts = 0,
        lockoutUntil = null,
        deviceCompromised = false;

  final AuthStatus status;
  final AuthUser? user;
  final String? errorMessage;
  final int failedAttempts;
  final DateTime? lockoutUntil;
  final bool deviceCompromised;

  bool get isAuthenticated => status == AuthStatus.authenticated && user != null;
  bool get isLockedOut => lockoutUntil != null && DateTime.now().isBefore(lockoutUntil!);

  AuthState copyWith({
    AuthStatus? status,
    AuthUser? user,
    bool clearUser = false,
    String? errorMessage,
    bool clearError = false,
    int? failedAttempts,
    DateTime? lockoutUntil,
    bool clearLockout = false,
    bool? deviceCompromised,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      failedAttempts: failedAttempts ?? this.failedAttempts,
      lockoutUntil: clearLockout ? null : (lockoutUntil ?? this.lockoutUntil),
      deviceCompromised: deviceCompromised ?? this.deviceCompromised,
    );
  }
}

final NotifierProvider<AuthController, AuthState> authControllerProvider =
    NotifierProvider<AuthController, AuthState>(AuthController.new);

class AuthController extends Notifier<AuthState> {
  @override
  AuthState build() {
    final SessionExpiryHub hub = ref.read(sessionExpiryHubProvider);
    hub.onSessionExpired = handleSessionExpired;
    ref.onDispose(() {
      if (hub.onSessionExpired == handleSessionExpired) {
        hub.onSessionExpired = null;
      }
    });
    Future<void>.microtask(restoreSession);
    return const AuthState.initial();
  }

  Future<void> restoreSession() async {
    final SecureStorageService storage = ref.read(secureStorageProvider);
    final DeviceIntegrityReport integrity = await ref.read(deviceIntegrityProvider).inspect();

    if (integrity.isCompromised && AppConfig.strictDeviceIntegrity) {
      await storage.clearAllSessionData();
      state = const AuthState(
        status: AuthStatus.unauthenticated,
        deviceCompromised: true,
        errorMessage: 'Perangkat terdeteksi tidak memenuhi standar keamanan (root/test-keys).',
      );
      return;
    }

    final String? token = await storage.getAccessToken();
    if (token == null || token.isEmpty) {
      state = AuthState(
        status: AuthStatus.unauthenticated,
        deviceCompromised: integrity.isCompromised,
      );
      return;
    }

    final DateTime? lastActivity = await storage.getLastActivity();
    if (lastActivity != null && DateTime.now().difference(lastActivity) >= AppConfig.idleTimeout) {
      await storage.clearAllSessionData();
      state = AuthState(
        status: AuthStatus.expired,
        deviceCompromised: integrity.isCompromised,
        errorMessage: 'Sesi berakhir karena tidak ada aktivitas. Silakan masuk kembali.',
      );
      return;
    }

    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      final AuthUser user = await ref.read(authRepositoryProvider).fetchMe();
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        deviceCompromised: integrity.isCompromised,
      );
    } catch (_) {
      await storage.clearAllSessionData();
      state = AuthState(
        status: AuthStatus.unauthenticated,
        deviceCompromised: integrity.isCompromised,
      );
    }
  }

  Future<bool> login({required String email, required String password}) async {
    if (state.isLockedOut) {
      final int secs = state.lockoutUntil!.difference(DateTime.now()).inSeconds + 1;
      state = state.copyWith(
        errorMessage: 'Terlalu banyak percobaan gagal. Tunggu $secs detik.',
      );
      return false;
    }

    final DeviceIntegrityReport integrity = await ref.read(deviceIntegrityProvider).inspect();
    if (integrity.isCompromised && AppConfig.strictDeviceIntegrity) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        deviceCompromised: true,
        errorMessage: 'Login ditolak: perangkat terdeteksi root/kompromi integritas.',
      );
      return false;
    }

    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    try {
      ref.read(authInterceptorProvider).bumpSessionRevision();
      final AuthUser user = await ref.read(authRepositoryProvider).login(
            email: email,
            password: password,
          );
      state = AuthState(
        status: AuthStatus.authenticated,
        user: user,
        failedAttempts: 0,
        deviceCompromised: integrity.isCompromised,
      );
      return true;
    } on ApiException catch (e) {
      final int attempts = state.failedAttempts + 1;
      DateTime? lockout;
      if (attempts >= 3) {
        final int cooldownSecs = attempts >= 5 ? 30 : 10;
        lockout = DateTime.now().add(Duration(seconds: cooldownSecs));
      }
      state = AuthState(
        status: AuthStatus.unauthenticated,
        errorMessage: e.message,
        failedAttempts: attempts,
        lockoutUntil: lockout,
        deviceCompromised: integrity.isCompromised,
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        errorMessage: 'Terjadi kesalahan saat masuk. Coba kembali.',
      );
      return false;
    }
  }

  Future<void> logout() async {
    ref.read(authInterceptorProvider).bumpSessionRevision();
    await ref.read(authRepositoryProvider).logout();
    state = AuthState(
      status: AuthStatus.unauthenticated,
      deviceCompromised: state.deviceCompromised,
    );
  }

  Future<void> handleSessionExpired() async {
    ref.read(authInterceptorProvider).bumpSessionRevision();
    await ref.read(secureStorageProvider).clearAllSessionData();
    state = AuthState(
      status: AuthStatus.expired,
      errorMessage: 'Sesi Anda telah berakhir. Silakan masuk kembali.',
      deviceCompromised: state.deviceCompromised,
    );
  }
}
