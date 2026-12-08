import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_helpers.dart';

final Provider<SupervisorRepository> supervisorRepositoryProvider =
    Provider<SupervisorRepository>((Ref ref) {
  return SupervisorRepository(ref.watch(apiClientProvider));
});

class SupervisorRepository {
  SupervisorRepository(this._dio);

  final Dio _dio;

  Future<List<Map<String, Object?>>> getRouteChanges() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/route-changes');
      return unwrapApiList(res.data, nestedKeys: const <String>['routeChanges', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> skipRouteChange(String id) async {
    try {
      await _dio.post<Object?>('/route-changes/${Uri.encodeComponent(id)}/skip');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> rejectRouteChange(String id) async {
    try {
      await _dio.patch<Object?>('/route-changes/${Uri.encodeComponent(id)}/reject');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getUnlockRequests() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/outlets/unlock-requests');
      return unwrapApiList(res.data, nestedKeys: const <String>['requests', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> handleUnlockRequest(String id, bool approved) async {
    try {
      await _dio.patch<Object?>(
        '/outlets/unlock-requests/${Uri.encodeComponent(id)}',
        data: <String, Object?>{'approved': approved},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getOffPjpList() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/absensi/off-pjp');
      return unwrapApiList(res.data, nestedKeys: const <String>['items', 'records', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> validateOffPjp(String id, bool approved, {String? note}) async {
    try {
      await _dio.patch<Object?>(
        '/absensi/off-pjp/${Uri.encodeComponent(id)}/validate',
        data: <String, Object?>{
          'approved': approved,
          if (!approved && note != null && note.trim().isNotEmpty) 'rejectionNote': note.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getLiveLocations() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/users/live-locations');
      return unwrapApiList(res.data, nestedKeys: const <String>['locations', 'users', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getClusters() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/clusters');
      return unwrapApiList(res.data, nestedKeys: const <String>['clusters', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
