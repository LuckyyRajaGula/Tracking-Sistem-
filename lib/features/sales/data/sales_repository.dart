import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/utils/json_helpers.dart';

final Provider<SalesRepository> salesRepositoryProvider = Provider<SalesRepository>((Ref ref) {
  return SalesRepository(ref.watch(apiClientProvider));
});

class SalesRepository {
  SalesRepository(this._dio);

  final Dio _dio;
  static const Uuid _uuid = Uuid();

  Future<Map<String, Object?>> getTodayPjp() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/pjp/today');
      return asJsonMap(unwrapApiData(res.data));
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> checkIn({
    required String pjpStopId,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime observedAt,
    String? photoDataUri,
    String? notes,
  }) async {
    try {
      await _dio.post<Object?>(
        '/absensi/${Uri.encodeComponent(pjpStopId)}/in',
        data: <String, Object?>{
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

  Future<void> checkOut({
    required String pjpStopId,
    required double latitude,
    required double longitude,
    required double accuracy,
    required DateTime observedAt,
    String? photoDataUri,
    String? notes,
    String? earlyReason,
  }) async {
    try {
      await _dio.post<Object?>(
        '/absensi/${Uri.encodeComponent(pjpStopId)}/out',
        data: <String, Object?>{
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'observedAt': observedAt.toUtc().toIso8601String(),
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
          if (notes != null && notes.trim().isNotEmpty) 'notes': notes.trim(),
          if (earlyReason != null && earlyReason.trim().isNotEmpty) 'earlyReason': earlyReason.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> submitOffPjp({
    required String outletName,
    required String address,
    required String reason,
    required double latitude,
    required double longitude,
    required double accuracy,
    String? outletId,
    String? photoDataUri,
  }) async {
    try {
      await _dio.post<Object?>(
        '/absensi/off-pjp',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          if (outletId != null && outletId.isNotEmpty) 'outletId': outletId,
          'outletName': outletName.trim(),
          'address': address.trim(),
          'reason': reason.trim(),
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> reportClosedStore({
    required String pjpId,
    required String pjpStopId,
    required String reason,
    String? photoDataUri,
  }) async {
    try {
      await _dio.post<Object?>(
        '/route-changes',
        data: <String, Object?>{
          'pjpId': pjpId,
          'pjpStopId': pjpStopId,
          'reason': reason.trim(),
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> requestUnlock({
    required String outletId,
    required String reason,
    String kind = 'GPS_LOCK',
  }) async {
    try {
      await _dio.post<Object?>(
        '/outlets/${Uri.encodeComponent(outletId)}/unlock-request',
        data: <String, Object?>{'reason': reason.trim(), 'kind': kind},
      );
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

  Future<List<Map<String, Object?>>> getProducts() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/products');
      return unwrapApiList(res.data, nestedKeys: const <String>['products', 'items', 'data']);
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

  Future<void> createOrder({
    required String outletId,
    required String productId,
    required int quantity,
    required String paymentType,
    String? pjpStopId,
  }) async {
    try {
      await _dio.post<Object?>(
        '/orders',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          if (pjpStopId != null && pjpStopId.isNotEmpty)
            'pjpStopId': pjpStopId
          else
            'outletId': outletId,
          'paymentType': paymentType,
          'items': <Map<String, Object?>>[
            <String, Object?>{'productId': productId, 'quantity': quantity},
          ],
        },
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

  Future<void> createNooRegistration({
    required String name,
    required String ownerName,
    required String address,
    required String phone,
    required String taxType,
    required String taxNumber,
    required double latitude,
    required double longitude,
    String? photoDataUri,
  }) async {
    try {
      await _dio.post<Object?>(
        '/customer-registrations',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          'name': name.trim(),
          'ownerName': ownerName.trim(),
          'address': address.trim(),
          if (phone.trim().isNotEmpty) 'phone': phone.trim(),
          'taxType': taxType,
          if (taxNumber.trim().isNotEmpty) 'taxNumber': taxNumber.trim(),
          'latitude': latitude,
          'longitude': longitude,
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
