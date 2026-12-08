import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';
import '../security/log_redactor.dart';
import '../security/secure_storage_service.dart';
import '../utils/json_helpers.dart';
import 'api_exception.dart';

typedef SessionExpiredCallback = Future<void> Function();

/// Hardened Dio interceptor:
/// - Injects `X-Request-Id` UUID correlation header on every call
/// - Attaches `Authorization: Bearer <accessToken>` from secure storage
/// - Performs single-flight token refresh on `401` guarded by `sessionRevision`
/// - Retries read-only GET once on `503`
class AuthInterceptor extends QueuedInterceptor {
  AuthInterceptor({
    required this._storage,
    required this._refreshDio,
    required this.onSessionExpired,
    Uuid? uuid,
  }) : _uuid = uuid ?? const Uuid();

  final SecureStorageService _storage;
  final Dio _refreshDio;
  final SessionExpiredCallback onSessionExpired;
  final Uuid _uuid;

  int _sessionRevision = 0;
  Future<String?>? _refreshFlight;

  void bumpSessionRevision() {
    _sessionRevision++;
    _refreshFlight = null;
  }

  static bool _isPublicEndpoint(String path) {
    final String normalized = path.split('?').first;
    return normalized == '/auth/login' ||
        normalized == '/auth/refresh' ||
        normalized == '/health' ||
        normalized.startsWith('/health/');
  }

  @override
  Future<void> onRequest(RequestOptions options, RequestInterceptorHandler handler) async {
    options.headers['X-Request-Id'] = _uuid.v4();
    options.headers.putIfAbsent('Accept', () => 'application/json');

    if (_isPublicEndpoint(options.path)) {
      handler.next(options);
      return;
    }

    final String? token = await _storage.getAccessToken();
    if (token == null || token.isEmpty) {
      handler.reject(
        DioException(
          requestOptions: options,
          type: DioExceptionType.badResponse,
          error: const ApiException(
            message: 'Sesi berakhir. Silakan masuk kembali.',
            statusCode: 401,
            code: 'SESSION_EXPIRED',
          ),
        ),
      );
      return;
    }

    options.headers['Authorization'] = 'Bearer $token';
    options.extra['_sessionRevision'] = _sessionRevision;
    options.extra['_sentAccessToken'] = token;
    handler.next(options);
  }

  @override
  Future<void> onError(DioException err, ErrorInterceptorHandler handler) async {
    final RequestOptions options = err.requestOptions;
    final int? statusCode = err.response?.statusCode;

    // Retry read-only GET once on 503 transient failure.
    if (statusCode == 503 &&
        options.method.toUpperCase() == 'GET' &&
        options.extra['_retried503'] != true) {
      options.extra['_retried503'] = true;
      await Future<void>.delayed(const Duration(milliseconds: 400));
      try {
        final Response<Object?> retryResponse = await _refreshDio.fetch<Object?>(options);
        handler.resolve(retryResponse);
        return;
      } on DioException catch (retryErr) {
        handler.next(retryErr);
        return;
      }
    }

    if (statusCode == 401 &&
        !_isPublicEndpoint(options.path) &&
        options.extra['_retried401'] != true) {
      final int reqRevision = (options.extra['_sessionRevision'] as int?) ?? _sessionRevision;
      if (reqRevision != _sessionRevision) {
        handler.reject(
          DioException(
            requestOptions: options,
            error: const ApiException(
              message: 'Sesi telah berubah. Muat ulang data untuk akun aktif.',
              statusCode: 401,
              code: 'SESSION_CHANGED',
            ),
          ),
        );
        return;
      }

      options.extra['_retried401'] = true;
      final String? newAccessToken = await _performSingleFlightRefresh(reqRevision);
      if (newAccessToken != null && newAccessToken.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $newAccessToken';
        try {
          final Response<Object?> retried = await _refreshDio.fetch<Object?>(options);
          handler.resolve(retried);
          return;
        } on DioException catch (retryErr) {
          handler.next(retryErr);
          return;
        }
      }

      await _storage.clearAllSessionData();
      bumpSessionRevision();
      await onSessionExpired();
    }

    handler.next(err);
  }

  Future<String?> _performSingleFlightRefresh(int expectedRevision) async {
    if (_refreshFlight != null) {
      return _refreshFlight;
    }

    final Completer<String?> completer = Completer<String?>();
    _refreshFlight = completer.future;

    try {
      final String? refreshToken = await _storage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        completer.complete(null);
        return null;
      }

      final Response<Object?> resp = await _refreshDio.post<Object?>(
        '/auth/refresh',
        data: <String, Object?>{'refreshToken': refreshToken},
      );

      if (expectedRevision != _sessionRevision) {
        completer.complete(null);
        return null;
      }

      final Map<String, Object?> body = asJsonMap(resp.data);
      final Map<String, Object?> payload = asJsonMap(body['data']);
      final String newAccessToken = readString(payload, 'accessToken');
      if (newAccessToken.isEmpty) {
        completer.complete(null);
        return null;
      }

      await _storage.updateAccessToken(newAccessToken);
      completer.complete(newAccessToken);
      return newAccessToken;
    } catch (_) {
      if (!completer.isCompleted) {
        completer.complete(null);
      }
      return null;
    } finally {
      _refreshFlight = null;
    }
  }
}

/// Debug-only log interceptor that scrubs Authorization headers, passwords, JWTs, NIK/NPWP & base64 images.
class RedactingDebugLogInterceptor extends Interceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        '[HTTP ->] ${options.method} ${options.path} headers=${LogRedactor.redactValue(options.headers)} body=${LogRedactor.redactValue(options.data)}',
      );
    }
    handler.next(options);
  }

  @override
  void onResponse(Response<Object?> response, ResponseInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        '[HTTP <-] ${response.statusCode} ${response.requestOptions.path}',
      );
    }
    handler.next(response);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    if (kDebugMode) {
      debugPrint(
        '[HTTP !!] ${err.response?.statusCode ?? 0} ${err.requestOptions.path}: ${LogRedactor.redactString(err.message ?? '')}',
      );
    }
    handler.next(err);
  }
}
