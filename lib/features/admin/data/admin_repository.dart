import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_helpers.dart';

final Provider<AdminRepository> adminRepositoryProvider = Provider<AdminRepository>((Ref ref) {
  return AdminRepository(ref.watch(apiClientProvider));
});

class AdminRepository {
  AdminRepository(this._dio);

  final Dio _dio;

  Future<Map<String, Object?>> getDashboardReport() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/reports/dashboard');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getOrders() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/orders');
      return unwrapApiList(res.data, nestedKeys: const <String>['orders', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> approveOrder(String id) async {
    try {
      await _dio.patch<Object?>('/orders/${Uri.encodeComponent(id)}/approve', data: const <String, Object?>{});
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
      final Response<Object?> res = await _dio.get<Object?>('/customer-registrations');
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

  Future<List<Map<String, Object?>>> getUsers() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/users?limit=100');
      return unwrapApiList(res.data, nestedKeys: const <String>['users', 'items', 'data']);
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

  Future<List<Map<String, Object?>>> getProducts() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/products');
      return unwrapApiList(res.data, nestedKeys: const <String>['products', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getDailyCalls() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/daily-calls');
      return unwrapApiList(res.data, nestedKeys: const <String>['calls', 'rows', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
