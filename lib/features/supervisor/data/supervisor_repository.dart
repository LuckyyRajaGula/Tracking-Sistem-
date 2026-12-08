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

  Future<List<Map<String, Object?>>> getOrders() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/orders?limit=100');
      return unwrapApiList(res.data, nestedKeys: const <String>['orders', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> approveOrder(String id) async {
    try {
      await _dio.patch<Object?>(
        '/orders/${Uri.encodeComponent(id)}/approve',
        data: const <String, Object?>{},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> rejectOrder(String id, String reason) async {
    try {
      await _dio.patch<Object?>(
        '/orders/${Uri.encodeComponent(id)}/reject',
        data: <String, Object?>{'reason': reason.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getNooRegistrations() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/customer-registrations?limit=100');
      return unwrapApiList(res.data, nestedKeys: const <String>['registrations', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> approveNoo(String id, {String note = ''}) async {
    try {
      await _dio.patch<Object?>(
        '/customer-registrations/${Uri.encodeComponent(id)}/approve',
        data: <String, Object?>{'note': note.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> rejectNoo(String id, String reason) async {
    try {
      await _dio.patch<Object?>(
        '/customer-registrations/${Uri.encodeComponent(id)}/reject',
        data: <String, Object?>{'reason': reason.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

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

  Future<List<Map<String, Object?>>> getReplacementOutlets(String routeChangeId) async {
    try {
      final Response<Object?> res =
          await _dio.get<Object?>('/route-changes/${Uri.encodeComponent(routeChangeId)}/replacements');
      return unwrapApiList(res.data, nestedKeys: const <String>['outlets', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> rerouteRouteChange(
    String routeChangeId,
    String replacementOutletId,
    String reason,
  ) async {
    try {
      await _dio.post<Object?>(
        '/route-changes/${Uri.encodeComponent(routeChangeId)}/reroute',
        data: <String, Object?>{
          'replacementOutletId': replacementOutletId,
          if (reason.trim().isNotEmpty) 'reason': reason.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> revisitRouteChange(
    String routeChangeId,
    String date,
    String time,
    String reason,
  ) async {
    try {
      await _dio.post<Object?>(
        '/route-changes/${Uri.encodeComponent(routeChangeId)}/revisit',
        data: <String, Object?>{
          'date': date.trim(),
          'time': time.trim(),
          'reason': reason.trim(),
        },
      );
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

  Future<Map<String, Object?>> getTeams() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/teams');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getPjpPlans() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/pjp/planning');
      return unwrapApiList(res.data, nestedKeys: const <String>['plans', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> publishPjpPlan(String id, int revision, String note) async {
    try {
      await _dio.post<Object?>(
        '/pjp/planning/${Uri.encodeComponent(id)}/publish',
        data: <String, Object?>{'revision': revision, 'note': note.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
