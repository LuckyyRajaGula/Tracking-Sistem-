import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_helpers.dart';

final Provider<DriverRepository> driverRepositoryProvider = Provider<DriverRepository>((Ref ref) {
  return DriverRepository(ref.watch(apiClientProvider));
});

class DriverRepository {
  DriverRepository(this._dio);

  final Dio _dio;
  static const Uuid _uuid = Uuid();

  Future<List<Map<String, Object?>>> getMyRoutes() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/routes?limit=50');
      return unwrapApiList(res.data, nestedKeys: const <String>['routes', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> startRoute(
    String routeId, {
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime observedAt,
    required String photoUrl,
    int? odometer,
    String? note,
  }) async {
    try {
      await _dio.post<Object?>(
        '/delivery/routes/${Uri.encodeComponent(routeId)}/actions',
        data: <String, Object?>{
          'action': 'START',
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'observedAt': observedAt.toUtc().toIso8601String(),
          'photoUrl': photoUrl,
          'odometer': ?odometer,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> returnRoute(
    String routeId, {
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime observedAt,
    required String photoUrl,
    int? odometer,
    double? fuelLiters,
    String? note,
  }) async {
    try {
      await _dio.post<Object?>(
        '/delivery/routes/${Uri.encodeComponent(routeId)}/actions',
        data: <String, Object?>{
          'action': 'RETURN',
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'observedAt': observedAt.toUtc().toIso8601String(),
          'photoUrl': photoUrl,
          'odometer': ?odometer,
          'fuelLiters': ?fuelLiters,
          if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> pingRouteLocation(
    String routeId, {
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime observedAt,
  }) async {
    try {
      await _dio.post<Object?>(
        '/delivery/routes/${Uri.encodeComponent(routeId)}/location',
        data: <String, Object?>{
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'observedAt': observedAt.toUtc().toIso8601String(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> submitStopArrive({
    required String stopId,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime observedAt,
    String? photoDataUri,
    String? notes,
  }) async {
    try {
      await _dio.post<Object?>(
        '/delivery/stops/${Uri.encodeComponent(stopId)}/attendance',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          'type': 'IN',
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'observedAt': observedAt.toUtc().toIso8601String(),
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> submitStopComplete({
    required String stopId,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime observedAt,
    String? photoDataUri,
    String? notes,
    required Map<String, Object?> result,
  }) async {
    try {
      await _dio.post<Object?>(
        '/delivery/stops/${Uri.encodeComponent(stopId)}/attendance',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          'type': 'OUT',
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'observedAt': observedAt.toUtc().toIso8601String(),
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          'result': result,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getMyIssues() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/delivery/my-issues');
      return unwrapApiList(res.data, nestedKeys: const <String>['issues', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> reportIssue(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/delivery/issues',
        data: <String, Object?>{'requestId': _uuid.v4(), ...payload},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
