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
      final Response<Object?> res = await _dio.get<Object?>('/delivery/routes');
      return unwrapApiList(res.data, nestedKeys: const <String>['routes', 'items', 'data']);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> submitStopAttendance({
    required String stopId,
    required double latitude,
    required double longitude,
    required double accuracy,
    String? photoDataUri,
    String? notes,
  }) async {
    try {
      await _dio.post<Object?>(
        '/delivery/stops/${Uri.encodeComponent(stopId)}/attendance',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> updateStopStatus({
    required String stopId,
    required String status,
    String? rejectReason,
    int? rejectedCartons,
    String? photoDataUri,
  }) async {
    try {
      await _dio.patch<Object?>(
        '/delivery/stops/${Uri.encodeComponent(stopId)}/status',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          'status': status,
          if (rejectReason != null && rejectReason.trim().isNotEmpty)
            'rejectReason': rejectReason.trim(),
          'rejectedCartons': ?rejectedCartons,
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
