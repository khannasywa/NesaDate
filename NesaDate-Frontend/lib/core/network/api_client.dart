import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// Central HTTP client for the NesaDate backend.
///
/// - Attaches `Authorization: Bearer <token>` from secure storage to every
///   request except login/register.
/// - On `401` from an authenticated endpoint, clears the stored token and
///   invokes [onUnauthorized] so the session layer can reset UI state.
/// - Logging intentionally records only method, path, and status code —
///   never headers, bodies, passwords, or tokens.
class ApiClient {
  ApiClient({required this.tokenStorage, Dio? dio, String? baseUrl})
    : dio = dio ?? Dio() {
    this.dio.options.baseUrl = _normalizeBaseUrl(
      baseUrl ?? AppConfig.apiBaseUrl,
    );
    this.dio.options.connectTimeout = const Duration(seconds: 15);
    this.dio.options.receiveTimeout = const Duration(seconds: 20);
    this.dio.options.headers = const {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
    };
    this.dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (!_isPublicAuthPath(options.path)) {
            final token = await tokenStorage.readToken();
            if (token != null && token.isNotEmpty) {
              options.headers['Authorization'] = 'Bearer $token';
            }
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          debugPrint(
            '[api] ${error.requestOptions.method} ${error.requestOptions.path}'
            ' -> ${error.response?.statusCode ?? 0}',
          );

          final statusCode = error.response?.statusCode;
          if (statusCode == 401 &&
              !_isPublicAuthPath(error.requestOptions.path)) {
            await tokenStorage.deleteToken();
            // Awaited so local session/profile cleanup finishes before the
            // caller observes the failure (no fire-and-forget race).
            await onUnauthorized?.call();
          }

          handler.next(error);
        },
      ),
    );
  }

  final Dio dio;
  final TokenStorage tokenStorage;

  /// Invoked (and awaited) when an authenticated request answers
  /// `401` (expired/revoked), after the stored token has been deleted.
  Future<void> Function()? onUnauthorized;

  static String _normalizeBaseUrl(String url) =>
      url.endsWith('/') ? url.substring(0, url.length - 1) : url;

  bool _isPublicAuthPath(String path) =>
      path.endsWith('/login') || path.endsWith('/register');

  Future<dynamic> get(String path, {Map<String, dynamic>? queryParameters}) =>
      _request(() => dio.get<dynamic>(path, queryParameters: queryParameters));

  Future<dynamic> post(String path, {Object? data}) =>
      _request(() => dio.post<dynamic>(path, data: data));

  Future<dynamic> patch(String path, {Object? data}) =>
      _request(() => dio.patch<dynamic>(path, data: data));

  Future<dynamic> put(String path, {Object? data}) =>
      _request(() => dio.put<dynamic>(path, data: data));

  Future<dynamic> delete(String path, {Object? data}) =>
      _request(() => dio.delete<dynamic>(path, data: data));

  /// Multipart POST (story/chat image uploads). Dio sets the multipart
  /// content type from [formData]; the Bearer interceptor still applies.
  Future<dynamic> postMultipart(String path, FormData formData) =>
      _request(() => dio.post<dynamic>(path, data: formData));

  /// Authenticated binary GET (own avatar media). Returns `null` on 404
  /// (no avatar stored yet); other failures surface as [ApiException].
  Future<Uint8List?> getBytes(String path) async {
    try {
      final response = await dio.get<List<int>>(
        path,
        options: Options(responseType: ResponseType.bytes),
      );
      final data = response.data;
      return data == null ? null : Uint8List.fromList(data);
    } on DioException catch (error) {
      if (error.response?.statusCode == 404) return null;
      throw ApiException.fromDio(error);
    }
  }

  Future<dynamic> _request(Future<Response<dynamic>> Function() call) async {
    try {
      final response = await call();
      return response.data;
    } on DioException catch (error) {
      throw ApiException.fromDio(error);
    }
  }
}
