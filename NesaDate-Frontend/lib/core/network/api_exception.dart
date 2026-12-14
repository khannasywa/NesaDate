import 'package:dio/dio.dart';

/// Typed failure surfaced by [ApiClient]. [statusCode] is 0 for
/// transport-level failures (no response received).
class ApiException implements Exception {
  const ApiException({
    required this.statusCode,
    required this.message,
    this.fieldErrors = const {},
  });

  final int statusCode;
  final String message;
  final Map<String, List<String>> fieldErrors;

  bool get isUnauthorized => statusCode == 401;
  bool get isForbidden => statusCode == 403;
  bool get isNotFound => statusCode == 404;
  bool get isValidation => statusCode == 422;
  bool get isRateLimited => statusCode == 429;
  bool get isNetworkError => statusCode == 0;

  factory ApiException.fromDio(DioException error) {
    final response = error.response;
    final statusCode = response?.statusCode ?? 0;

    if (statusCode == 0) {
      return const ApiException(
        statusCode: 0,
        message:
            'Tidak dapat terhubung ke server. Periksa koneksi internet kamu.',
      );
    }

    var message = 'Terjadi kesalahan. Silakan coba lagi.';
    var fieldErrors = <String, List<String>>{};

    final data = response?.data;
    if (data is Map) {
      final serverMessage = data['message'];
      if (serverMessage is String && serverMessage.isNotEmpty) {
        message = serverMessage;
      }

      final errors = data['errors'];
      if (errors is Map) {
        fieldErrors = errors.map(
          (key, value) => MapEntry(
            key.toString(),
            value is List
                ? value.map((item) => item.toString()).toList()
                : <String>[value.toString()],
          ),
        );
      }
    }

    return ApiException(
      statusCode: statusCode,
      message: message,
      fieldErrors: fieldErrors,
    );
  }

  @override
  String toString() => 'ApiException($statusCode): $message';
}
