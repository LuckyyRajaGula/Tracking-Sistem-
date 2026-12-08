import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  Future<Map<String, Object?>> getDashboard() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/dashboard');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getPackingLists() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/packing-lists');
      return unwrapApiList(res.data, nestedKeys: const <String>['packingLists', 'items', 'data']);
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

  Future<List<Map<String, Object?>>> getRoutes() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/routes');
      return unwrapApiList(res.data, nestedKeys: const <String>['routes', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updateRouteStatus(String id, String status) async {
    try {
      await _dio.patch<Object?>(
        '/delivery/routes/${Uri.encodeComponent(id)}/status',
        data: <String, Object?>{'status': status},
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
