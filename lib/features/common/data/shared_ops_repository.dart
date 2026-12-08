import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_helpers.dart';

final Provider<SharedOpsRepository> sharedOpsRepositoryProvider = Provider<SharedOpsRepository>((Ref ref) {
  return SharedOpsRepository(ref.watch(apiClientProvider));
});

class SharedOpsRepository {
  SharedOpsRepository(this._dio);

  final Dio _dio;

  Future<Map<String, Object?>> getRuntimeConfig() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/config/runtime');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getMyAttendance() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/staff-attendance');
      return unwrapApiList(res.data, nestedKeys: const <String>['activities', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> submitStaffAttendance(Map<String, Object?> payload) async {
    try {
      final Response<Object?> res = await _dio.post<Object?>('/staff-attendance', data: payload);
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getAttendanceReport({String? date}) async {
    try {
      final Response<Object?> res = await _dio.get<Object?>(
        '/staff-attendance/report',
        queryParameters: date != null && date.isNotEmpty ? <String, Object?>{'date': date} : null,
      );
      return unwrapApiList(res.data, nestedKeys: const <String>['rows', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getFollowUps({String status = 'ALL'}) async {
    try {
      final Response<Object?> res = await _dio.get<Object?>(
        '/staff-attendance/follow-ups',
        queryParameters: <String, Object?>{'status': status, 'limit': 100},
      );
      return unwrapApiList(res.data, nestedKeys: const <String>['followUps', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> submitFollowUp(String id, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/staff-attendance/follow-ups/${Uri.encodeComponent(id)}',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> reviewFollowUp(
    String id, {
    required String decision,
    required String note,
    required String submissionId,
  }) async {
    try {
      await _dio.post<Object?>(
        '/staff-attendance/follow-ups/${Uri.encodeComponent(id)}/review',
        data: <String, Object?>{
          'decision': decision,
          'note': note.trim(),
          'submissionId': submissionId,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getAttentionQueue({
    String filter = 'WORK',
    String category = 'ALL',
    String search = '',
  }) async {
    try {
      final Response<Object?> res = await _dio.get<Object?>(
        '/attention',
        queryParameters: <String, Object?>{
          'filter': filter,
          'category': category,
          if (search.trim().isNotEmpty) 'search': search.trim(),
          'limit': 100,
        },
      );
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getMyExceptions() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/attention/my-exceptions');
      return unwrapApiList(res.data, nestedKeys: const <String>['exceptions', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> clarifyException(String id, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/attention/exceptions/${Uri.encodeComponent(id)}/clarify',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> resolveException(String id, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/attention/exceptions/${Uri.encodeComponent(id)}',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getFieldTasks({String? status}) async {
    try {
      final Response<Object?> res = await _dio.get<Object?>(
        '/outlets/field-tasks',
        queryParameters: status != null ? <String, Object?>{'status': status} : null,
      );
      return unwrapApiList(res.data, nestedKeys: const <String>['tasks', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> actOnFieldTask(String taskId, Map<String, Object?> payload) async {
    try {
      await _dio.patch<Object?>(
        '/outlets/field-tasks/${Uri.encodeComponent(taskId)}',
        data: payload,
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<Map<String, Object?>> getOutletValidationSummary() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/outlets/validation-summary');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getOutletReviews() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/outlets/reviews');
      return unwrapApiList(res.data, nestedKeys: const <String>['reviews', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> openOutletReview(String outletId, String reason) async {
    try {
      await _dio.post<Object?>(
        '/outlets/${Uri.encodeComponent(outletId)}/reviews',
        data: <String, Object?>{'reason': reason.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> assignOutletFieldTask(
    String outletId,
    String reviewId,
    Map<String, Object?> payload,
  ) async {
    try {
      await _dio.post<Object?>(
        '/outlets/${Uri.encodeComponent(outletId)}/reviews/${Uri.encodeComponent(reviewId)}/field-task',
        data: payload,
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

  Future<void> createVehicle(Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>('/vehicles', data: payload);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updateVehicleCondition(String id, String condition, String note) async {
    try {
      await _dio.patch<Object?>(
        '/vehicles/${Uri.encodeComponent(id)}/condition',
        data: <String, Object?>{'condition': condition, 'note': note.trim()},
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> addVehicleMaintenance(String id, Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/vehicles/${Uri.encodeComponent(id)}/maintenance',
        data: payload,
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

  Future<List<Map<String, Object?>>> getTeamSales() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/teams');
      final Map<String, Object?> payload = asJsonMap(unwrapApiData(res.data));
      return asJsonList(payload['sales']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> pingSalesLocation({
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    try {
      await _dio.post<Object?>(
        '/users/location',
        data: <String, Object?>{
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': ?accuracy,
          'observedAt': DateTime.now().toUtc().toIso8601String(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
