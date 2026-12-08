import 'package:dio/dio.dart';
import '../utils/json_helpers.dart';

/// Typed API exception that maps HTTP & network errors into safe user-facing messages
/// without exposing raw stack traces or backend internals.
class ApiException implements Exception {
  const ApiException({
    required this.message,
    this.statusCode,
    this.code,
  });

  final String message;
  final int? statusCode;
  final String? code;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isConflict => statusCode == 409;

  factory ApiException.fromDio(DioException error) {
    if (error.error is ApiException) {
      return error.error as ApiException;
    }

    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          message: 'Server terlalu lama merespons. Silakan coba lagi; perubahan belum dikonfirmasi.',
          statusCode: 408,
          code: 'REQUEST_TIMEOUT',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          message: 'Tidak dapat terhubung ke server. Periksa koneksi internet atau TLS perangkat.',
          statusCode: 0,
          code: 'CONNECTION_ERROR',
        );
      case DioExceptionType.badCertificate:
        return const ApiException(
          message: 'Verifikasi sertifikat keamanan TLS gagal. Koneksi dibatalkan demi keamanan.',
          statusCode: 495,
          code: 'TLS_PINNING_FAILED',
        );
      case DioExceptionType.cancel:
        return const ApiException(
          message: 'Permintaan dibatalkan.',
          statusCode: 499,
          code: 'CANCELLED',
        );
      case DioExceptionType.badResponse:
        final Response<Object?>? resp = error.response;
        final int status = resp?.statusCode ?? 500;
        final Map<String, Object?> body = asJsonMap(resp?.data);
        String msg = readString(body, 'message');
        if (msg.isEmpty && body['errors'] is List) {
          final List<Map<String, Object?>> errs = asJsonList(body['errors']);
          if (errs.isNotEmpty) {
            msg = readString(errs.first, 'message');
          }
        }
        if (msg.isEmpty) {
          if (status == 401) {
            msg = 'Sesi berakhir atau tidak valid. Silakan masuk kembali.';
          } else if (status == 403) {
            msg = 'Anda tidak memiliki izin untuk aksi ini.';
          } else if (status == 429) {
            msg = 'Terlalu banyak percobaan. Tunggu beberapa saat sebelum mencoba lagi.';
          } else if (status >= 500) {
            msg = 'Terjadi gangguan pada server ($status). Coba beberapa saat lagi.';
          } else {
            msg = 'Permintaan gagal ($status).';
          }
        }
        return ApiException(
          message: msg,
          statusCode: status,
          code: readString(body, 'code', fallback: 'HTTP_$status'),
        );
      case DioExceptionType.unknown:
        return const ApiException(
          message: 'Gagal menghubungi server. Periksa jaringan Anda.',
          statusCode: 0,
          code: 'NETWORK_ERROR',
        );
    }
  }

  @override
  String toString() => message;
}
