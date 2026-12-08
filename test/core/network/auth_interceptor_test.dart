import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:st_flutter/core/network/auth_interceptor.dart';
import 'package:st_flutter/core/security/secure_storage_service.dart';

class _InMemorySecureStorage extends FlutterSecureStorage {
  final Map<String, String> _db = <String, String>{};

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value == null) {
      _db.remove(key);
    } else {
      _db[key] = value;
    }
  }

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      _db[key];

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _db.remove(key);
  }
}

class _FakeAdapter implements HttpClientAdapter {
  _FakeAdapter(this.handler);

  final Future<ResponseBody> Function(RequestOptions options) handler;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) =>
      handler(options);
}

void main() {
  group('AuthInterceptor', () {
    test('injects X-Request-Id and Bearer token, refreshes once on 401 and retries', () async {
      final SecureStorageService storage = SecureStorageService(storage: _InMemorySecureStorage());
      await storage.saveSession(accessToken: 'expired_access', refreshToken: 'valid_refresh');

      int refreshCalls = 0;
      bool expiredNotified = false;

      final Dio refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'));
      refreshDio.httpClientAdapter = _FakeAdapter((RequestOptions opts) async {
        if (opts.path == '/auth/refresh') {
          refreshCalls++;
          return ResponseBody.fromString(
            '{"success":true,"data":{"accessToken":"fresh_access"}}',
            200,
            headers: <String, List<String>>{
              Headers.contentTypeHeader: <String>[Headers.jsonContentType],
            },
          );
        }
        return ResponseBody.fromString(
          '{"success":true,"data":{"ok":true,"auth":"${opts.headers['Authorization']}"}}',
          200,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      });

      final Dio mainDio = Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'));
      mainDio.httpClientAdapter = _FakeAdapter((RequestOptions opts) async {
        expect(opts.headers['X-Request-Id'], isNotNull);
        return ResponseBody.fromString(
          '{"message":"expired"}',
          401,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      });

      mainDio.interceptors.add(
        AuthInterceptor(
          storage: storage,
          refreshDio: refreshDio,
          onSessionExpired: () async {
            expiredNotified = true;
          },
        ),
      );

      final Response<Object?> res = await mainDio.get<Object?>('/pjp/today');
      expect(res.statusCode, 200);
      expect(refreshCalls, 1);
      expect(expiredNotified, isFalse);
      expect(await storage.getAccessToken(), 'fresh_access');
    });

    test('wipes storage and triggers onSessionExpired when refresh fails', () async {
      final SecureStorageService storage = SecureStorageService(storage: _InMemorySecureStorage());
      await storage.saveSession(accessToken: 'expired_access', refreshToken: 'revoked_refresh');

      bool expiredNotified = false;
      final Dio refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'));
      refreshDio.httpClientAdapter = _FakeAdapter((RequestOptions opts) async {
        return ResponseBody.fromString(
          '{"message":"Sesi telah dicabut"}',
          401,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      });

      final Dio mainDio = Dio(BaseOptions(baseUrl: 'https://api.test/api/v1'));
      mainDio.httpClientAdapter = _FakeAdapter((RequestOptions opts) async {
        return ResponseBody.fromString(
          '{"message":"expired"}',
          401,
          headers: <String, List<String>>{
            Headers.contentTypeHeader: <String>[Headers.jsonContentType],
          },
        );
      });

      mainDio.interceptors.add(
        AuthInterceptor(
          storage: storage,
          refreshDio: refreshDio,
          onSessionExpired: () async {
            expiredNotified = true;
          },
        ),
      );

      await expectLater(
        () => mainDio.get<Object?>('/orders'),
        throwsA(isA<DioException>()),
      );
      expect(expiredNotified, isTrue);
      expect(await storage.getAccessToken(), isNull);
      expect(await storage.getRefreshToken(), isNull);
    });
  });
}
