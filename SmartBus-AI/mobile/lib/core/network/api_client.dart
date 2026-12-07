import 'package:cookie_jar/cookie_jar.dart';
import 'package:dio/dio.dart';
import 'package:dio_cookie_manager/dio_cookie_manager.dart';
import 'package:flutter/foundation.dart';
import '../../data/datasources/local_storage_service.dart';
import '../constants/app_constants.dart';

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode, this.isNetworkError = false});

  final String message;
  final int? statusCode;
  final bool isNetworkError;

  @override
  String toString() => message;
}

/// Centralized Dio HTTP client with session cookies, CSRF handling, Bearer token injection, and error parsing.
class ApiClient {
  ApiClient._() {
    _cookieJar = CookieJar();
    _dio = Dio(
      BaseOptions(
        baseUrl: AppConstants.defaultBaseUrl,
        connectTimeout: AppConstants.apiTimeout,
        receiveTimeout: AppConstants.apiTimeout,
        sendTimeout: AppConstants.apiTimeout,
        headers: {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );

    if (!kIsWeb) {
      _dio.interceptors.add(CookieManager(_cookieJar));
    }

    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          if (_authToken != null && _authToken!.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $_authToken';
          }
          final isWrite = const ['POST', 'PUT', 'PATCH', 'DELETE'].contains(options.method.toUpperCase());
          if (isWrite && options.path != '/api/auth/csrf-token') {
            if (_csrfToken == null || _csrfToken!.isEmpty) {
              await ensureCsrfToken();
            }
            if (_csrfToken != null && _csrfToken!.isNotEmpty) {
              options.headers['X-CSRFToken'] = _csrfToken;
            }
          }
          handler.next(options);
        },
        onError: (err, handler) async {
          // Refresh CSRF token once if Flask rejected an expired CSRF token
          if (err.response?.statusCode == 400 &&
              (err.response?.data?.toString().toLowerCase().contains('csrf') ?? false) &&
              err.requestOptions.extra['retried_csrf'] != true) {
            _csrfToken = null;
            await ensureCsrfToken();
            final req = err.requestOptions;
            req.extra['retried_csrf'] = true;
            if (_csrfToken != null) {
              req.headers['X-CSRFToken'] = _csrfToken;
            }
            try {
              final response = await _dio.fetch(req);
              return handler.resolve(response);
            } catch (_) {}
          }
          handler.next(err);
        },
      ),
    );
  }

  static final ApiClient instance = ApiClient._();

  late final Dio _dio;
  late final CookieJar _cookieJar;
  String? _authToken;
  String? _csrfToken;

  Dio get dio => _dio;
  String get baseUrl => _dio.options.baseUrl;
  String? get authToken => _authToken;

  Future<void> init() async {
    final savedUrl = await LocalStorageService.instance.getBaseUrl();
    _dio.options.baseUrl = savedUrl;
    _authToken = await LocalStorageService.instance.getAuthToken();
  }

  Future<void> updateBaseUrl(String newUrl) async {
    final normalized = newUrl.trim().replaceAll(RegExp(r'/+$'), '');
    _dio.options.baseUrl = normalized;
    _csrfToken = null;
    await LocalStorageService.instance.setBaseUrl(normalized);
  }

  void setSessionTokens({String? authToken, String? csrfToken}) {
    if (authToken != null) _authToken = authToken;
    if (csrfToken != null) _csrfToken = csrfToken;
  }

  void clearSessionTokens() {
    _authToken = null;
    _csrfToken = null;
    _cookieJar.deleteAll();
  }

  Future<void> ensureCsrfToken() async {
    try {
      final resp = await _dio.get('/api/auth/csrf-token');
      final data = resp.data;
      if (data is Map && data['csrf_token'] is String) {
        _csrfToken = data['csrf_token'] as String;
      }
    } catch (_) {
      // Ignored here; caller will receive network error if backend unreachable
    }
  }

  Future<Map<String, dynamic>> getJson(String path, {Map<String, dynamic>? query}) async {
    try {
      final resp = await _dio.get(path, queryParameters: query);
      return _unwrapMap(resp.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> postJson(String path, {Map<String, dynamic>? body}) async {
    try {
      final resp = await _dio.post(path, data: body ?? <String, dynamic>{});
      return _unwrapMap(resp.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> putJson(String path, {Map<String, dynamic>? body}) async {
    try {
      final resp = await _dio.put(path, data: body ?? <String, dynamic>{});
      return _unwrapMap(resp.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Future<Map<String, dynamic>> deleteJson(String path) async {
    try {
      final resp = await _dio.delete(path);
      return _unwrapMap(resp.data);
    } on DioException catch (e) {
      throw _mapError(e);
    }
  }

  Map<String, dynamic> _unwrapMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    if (data is Map) return data.cast<String, dynamic>();
    return {'data': data};
  }

  ApiException _mapError(DioException e) {
    final status = e.response?.statusCode;
    final data = e.response?.data;
    if (data is Map && data['error'] != null) {
      return ApiException(data['error'].toString(), statusCode: status);
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return ApiException(
        'Cannot reach SmartBus server at ${_dio.options.baseUrl}. Check Wi-Fi/server URL or enable Demo Mode.',
        statusCode: status,
        isNetworkError: true,
      );
    }
    return ApiException(e.message ?? 'Unexpected server error', statusCode: status);
  }
}
