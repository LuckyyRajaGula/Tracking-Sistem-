import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_helpers.dart';

final Provider<AdminRepository> adminRepositoryProvider = Provider<AdminRepository>((Ref ref) {
  return AdminRepository(ref.watch(apiClientProvider));
});

class AdminRepository {
  AdminRepository(this._dio);

  final Dio _dio;
  static const Uuid _uuid = Uuid();

  Future<Map<String, Object?>> getDashboardReport() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/reports/dashboard');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getWeeklyReport() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/reports/weekly');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getMtdReport() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/reports/mtd');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getDailyCalls() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/daily-calls');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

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

  Future<void> approveNoo(String id) async {
    try {
      await _dio.patch<Object?>(
        '/customer-registrations/${Uri.encodeComponent(id)}/approve',
        data: const <String, Object?>{'note': ''},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> finalizeNoo(
    String id, {
    String? customerCode,
    String? clusterId,
    String? note,
  }) async {
    try {
      await _dio.post<Object?>(
        '/customer-registrations/${Uri.encodeComponent(id)}/finalize',
        data: <String, Object?>{
          if (customerCode != null && customerCode.trim().isNotEmpty)
            'customerCode': customerCode.trim(),
          if (clusterId != null && clusterId.trim().isNotEmpty) 'clusterId': clusterId.trim(),
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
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

  Future<List<Map<String, Object?>>> getPackingCandidates() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/orders/packing-candidates');
      return unwrapApiList(res.data, nestedKeys: const <String>['orders', 'candidates', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getPackingLists() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/packing-lists?limit=100');
      return unwrapApiList(res.data, nestedKeys: const <String>['packingLists', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> createPackingList(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/delivery/packing-lists',
        data: <String, Object?>{'requestId': _uuid.v4(), ...payload},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> changePackingStatus(String id, String action) async {
    try {
      await _dio.patch<Object?>(
        '/delivery/packing-lists/${Uri.encodeComponent(id)}/status',
        data: <String, Object?>{'action': action},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deletePackingList(String id) async {
    try {
      await _dio.delete<Object?>('/delivery/packing-lists/${Uri.encodeComponent(id)}');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getDeliveryOperations({String? date}) async {
    try {
      final Response<Object?> res = await _dio.get<Object?>(
        '/delivery/operations',
        queryParameters: date != null && date.isNotEmpty ? <String, Object?>{'date': date} : null,
      );
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getDeliveryIssues() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/issues');
      return unwrapApiList(res.data, nestedKeys: const <String>['issues', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> resolveDeliveryIssue(String id, String resolution) async {
    try {
      await _dio.patch<Object?>(
        '/delivery/issues/${Uri.encodeComponent(id)}/resolve',
        data: <String, Object?>{'resolution': resolution.trim()},
      );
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

  Future<List<Map<String, Object?>>> getUsers() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/users?limit=100');
      return unwrapApiList(res.data, nestedKeys: const <String>['users', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> createUser(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>('/users', data: payload);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> resetUserPassword(String id, String password) async {
    try {
      await _dio.put<Object?>(
        '/users/${Uri.encodeComponent(id)}/password',
        data: <String, Object?>{'password': password},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getOutlets() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/outlets?limit=100');
      return unwrapApiList(res.data, nestedKeys: const <String>['outlets', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> createOutlet(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/outlets',
        data: <String, Object?>{'requestId': _uuid.v4(), ...payload},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updateOutlet(String id, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/outlets/${Uri.encodeComponent(id)}',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getProducts() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/products');
      return unwrapApiList(res.data, nestedKeys: const <String>['products', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> createProduct(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>('/products', data: payload);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updateProduct(String id, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/products/${Uri.encodeComponent(id)}',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getDivisions() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/divisions');
      return unwrapApiList(res.data, nestedKeys: const <String>['divisions', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> createDivision(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>('/divisions', data: payload);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updateDivision(String id, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/divisions/${Uri.encodeComponent(id)}',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getRoles() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/roles');
      return unwrapApiList(res.data, nestedKeys: const <String>['roles', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getSystemConfigs() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/config');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updateSystemConfig(String key, Object? value) async {
    try {
      await _dio.put<Object?>(
        '/config/${Uri.encodeComponent(key)}',
        data: <String, Object?>{'value': value},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
