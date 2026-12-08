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
      final Object? raw = unwrapApiData(res.data);
      if (raw == null) return const <String, Object?>{};
      return asJsonMap(raw);
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getPjpTemplates() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/pjp/templates');
      return unwrapApiList(res.data, nestedKeys: const <String>['templates', 'items', 'data']);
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
    String? reason,
    double? orderAmount,
    int? skuSold,
    List<String>? productIds,
    Map<String, Object?>? visitOutcome,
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
          if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
          'orderAmount': ?orderAmount,
          'skuSold': ?skuSold,
          if (productIds != null && productIds.isNotEmpty) 'productIds': productIds,
          'visitOutcome': ?visitOutcome,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<List<Map<String, Object?>>> getOffPjpList() async {
    try {
      final Response<Object?> res = await _dio.get<Object?>('/absensi/off-pjp');
      return unwrapApiList(res.data, nestedKeys: const <String>['items', 'data']);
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
    String? customerName,
    String? phone,
    String? photoDataUri,
    Map<String, Object?>? visitOutcome,
  }) async {
    try {
      await _dio.post<Object?>(
        '/absensi/off-pjp',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          if (outletId != null && outletId.isNotEmpty) 'outletId': outletId,
          'outletName': outletName.trim(),
          if (customerName != null && customerName.trim().isNotEmpty)
            'customerName': customerName.trim(),
          if (phone != null && phone.trim().isNotEmpty) 'phone': phone.trim(),
          'address': address.trim(),
          'reason': reason.trim(),
          'latitude': latitude,
          'longitude': longitude,
          'accuracy': accuracy,
          'observedAt': DateTime.now().toUtc().toIso8601String(),
          if (photoDataUri != null && photoDataUri.isNotEmpty) 'photoUrl': photoDataUri,
          'visitOutcome': ?visitOutcome,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> reportClosedStore({
    required String pjpStopId,
    required String reason,
    String? photoDataUri,
  }) async {
    try {
      await _dio.post<Object?>(
        '/route-changes',
        data: <String, Object?>{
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
    String kind = 'BOTH',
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
      final Response<Object?> res = await _dio.get<Object?>('/orders?limit=100');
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
    required List<Map<String, Object?>> items,
    required String paymentType,
    String? pjpStopId,
    String? outletId,
    String? contextReason,
  }) async {
    assert(
      (pjpStopId != null && pjpStopId.isNotEmpty) != (outletId != null && outletId.isNotEmpty),
      'Provide exactly one of pjpStopId or outletId',
    );
    try {
      await _dio.post<Object?>(
        '/orders',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          if (pjpStopId != null && pjpStopId.isNotEmpty)
            'pjpStopId': pjpStopId
          else
            'outletId': outletId,
          if (contextReason != null && contextReason.trim().isNotEmpty)
            'contextReason': contextReason.trim(),
          'paymentType': paymentType,
          'items': items,
        },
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

  Future<void> createNooRegistration({
    required String name,
    required String ownerName,
    required String address,
    required String phone,
    required String taxType,
    required String taxNumber,
    required double latitude,
    required double longitude,
    required String photoDataUri,
    required String taxDocumentUrl,
    required Map<String, Object?> locationEvidence,
    String division = 'BELFOODS',
    String locationType = 'PINGGIR_JALAN',
    String channel = 'GENERAL_TRADE',
    String subChannel = 'TOKO_RETAIL',
    String channelTier = 'BRONZE_C',
    String paymentType = 'CASH',
    int termOfPaymentDays = 0,
    String visitWeekSchedule = 'ALL_WEEK',
    String? visitDays,
    String area = '',
    String city = '',
  }) async {
    try {
      await _dio.post<Object?>(
        '/customer-registrations',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          'division': division,
          'name': name.trim(),
          'ownerName': ownerName.trim(),
          'address': address.trim(),
          if (phone.trim().isNotEmpty) 'phone': phone.trim(),
          'locationType': locationType,
          'mappingLocation': '$latitude, $longitude',
          'taxType': taxType,
          if (taxNumber.trim().isNotEmpty) 'taxNumber': taxNumber.trim(),
          'taxName': name.trim(),
          'taxAddress': address.trim(),
          'taxDocumentUrl': taxDocumentUrl,
          'photoUrl': photoDataUri,
          'latitude': latitude,
          'longitude': longitude,
          'locationEvidence': locationEvidence,
          'channel': channel,
          'subChannel': subChannel,
          'channelTier': channelTier,
          'paymentType': paymentType,
          'termOfPaymentDays': termOfPaymentDays,
          'visitWeekSchedule': visitWeekSchedule,
          if (visitDays != null && visitDays.trim().isNotEmpty) 'visitDays': visitDays.trim(),
          'area': area.trim(),
          'city': city.trim(),
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }

  Future<void> reviseNooRegistration(String id, Map<String, Object?> payload) async {
    try {
      await _dio.post<Object?>(
        '/customer-registrations/${Uri.encodeComponent(id)}/revise',
        data: <String, Object?>{
          'requestId': _uuid.v4(),
          ...payload,
        },
      );
    } on DioException catch (e) {
      throw ApiException.fromDio(e);
    }
  }
}
