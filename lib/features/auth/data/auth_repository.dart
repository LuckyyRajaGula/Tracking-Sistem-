import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/security/secure_storage_service.dart';
import '../../../core/utils/json_helpers.dart';
import '../domain/auth_user.dart';

final Provider<AuthRepository> authRepositoryProvider = Provider<AuthRepository>((Ref ref) {
  return AuthRepository(
    dio: ref.watch(apiClientProvider),
    storage: ref.watch(secureStorageProvider),
  );
});

class AuthRepository {
  AuthRepository({
    required this._dio,
    required this._storage,
  });

  final Dio _dio;
  final SecureStorageService _storage;

  Future<AuthUser> login({
    required String email,
    required String password,
  }) async {
    try {
      final Response<Object?> response = await _dio.post<Object?>(
        '/auth/login',
        data: <String, Object?>{
          'email': email.trim().toLowerCase(),
          'password': password,
        },
      );

      final Map<String, Object?> data = asJsonMap(unwrapApiData(response.data));
      final String accessToken = readString(data, 'accessToken').isNotEmpty
          ? readString(data, 'accessToken')
          : readString(data, 'token');
      final String refreshToken = readString(data, 'refreshToken');
      final Map<String, Object?> userMap = asJsonMap(data['user']);

      if (accessToken.isEmpty || userMap.isEmpty) {
        throw const ApiException(
          message: 'Respons autentikasi tidak lengkap dari server.',
          statusCode: 502,
          code: 'INVALID_AUTH_PAYLOAD',
        );
      }

      final AuthUser user = AuthUser.fromJson(userMap);
      await _storage.saveSession(
        accessToken: accessToken,
        refreshToken: refreshToken,
        userMap: user.toJson(),
      );
      return user;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    } on FormatException catch (e) {
      throw ApiException(message: e.message, statusCode: 502);
    }
  }

  /// Authoritative server check (`GET /auth/me`) so locally cached roles cannot be trusted blindly.
  Future<AuthUser> fetchMe() async {
    try {
      final Response<Object?> response = await _dio.get<Object?>('/auth/me');
      final Map<String, Object?> userMap = asJsonMap(unwrapApiData(response.data));
      final AuthUser user = AuthUser.fromJson(userMap);
      final String? token = await _storage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        await _storage.saveSession(accessToken: token, userMap: user.toJson());
      }
      return user;
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    } on FormatException catch (e) {
      throw ApiException(message: e.message, statusCode: 502);
    }
  }

  Future<void> logout() async {
    try {
      await _dio.post<Object?>('/auth/logout');
    } catch (_) {
      // Always proceed to wipe local keystore even if server revocation call fails offline.
    } finally {
      await _storage.clearAllSessionData();
    }
  }
}
