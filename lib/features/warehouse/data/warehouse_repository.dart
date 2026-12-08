import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_helpers.dart';

final Provider<WarehouseRepository> warehouseRepositoryProvider =
    Provider<WarehouseRepository>((Ref ref) {
  return WarehouseRepository(ref.watch(apiClientProvider));
});

class WarehouseRepository {
  WarehouseRepository(this._dio);

  final Dio _dio;
  static const Uuid _uuid = Uuid();

  Future<List<Map<String, Object?>>> getPackingLists({bool remainingOnly = false}) async {
    try {
      final Response<Object?> res = await _dio.get<Object?>(
        '/delivery/packing-lists',
        queryParameters: <String, Object?>{
          'limit': 100,
          if (remainingOnly) 'remainingOnly': 'true',
        },
      );
      return unwrapApiList(res.data, nestedKeys: const <String>['packingLists', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getRoutes() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/routes?limit=100');
      return unwrapApiList(res.data, nestedKeys: const <String>['routes', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getDeliveryDrivers() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/drivers');
      return unwrapApiList(res.data, nestedKeys: const <String>['drivers', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> createRoute(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/delivery/routes',
        data: <String, Object?>{'requestId': _uuid.v4(), ...payload},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> deleteRoute(String routeId) async {
    try {
      await _dio.delete<Object?>('/delivery/routes/${Uri.encodeComponent(routeId)}');
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> runRouteAction(String routeId, Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/delivery/routes/${Uri.encodeComponent(routeId)}/actions',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getOperations({String? date}) async {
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

  Future<void> receiveStopReturn(String stopId, Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/delivery/stops/${Uri.encodeComponent(stopId)}/return',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getIssues() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/issues');
      return unwrapApiList(res.data, nestedKeys: const <String>['issues', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> createIssue(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/delivery/issues',
        data: <String, Object?>{'requestId': _uuid.v4(), ...payload},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> actOnIssue(String id, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/delivery/issues/${Uri.encodeComponent(id)}/actions',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> resolveIssue(String id, String resolution) async {
    try {
      await _dio.patch<Object?>(
        '/delivery/issues/${Uri.encodeComponent(id)}/resolve',
        data: <String, Object?>{'resolution': resolution.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getVehicles() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/vehicles');
      return unwrapApiList(res.data, nestedKeys: const <String>['vehicles', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
