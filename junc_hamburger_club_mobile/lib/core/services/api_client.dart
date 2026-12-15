import 'package:dio/dio.dart';
import '../constants/api_constants.dart';

/// Dio の薄いラッパー。
///
/// - Repository の Api 実装は **相対パス** (`/burgers` 等) で呼ぶ
/// - テストでは `ApiClient.forTest(dio)` で http_mock_adapter 付き Dio を差し替え
/// - Phase 2 で Auth Interceptor / トークン保持を追加する想定
class ApiClient {
  final Dio _dio;

  ApiClient() : _dio = _buildDefaultDio();

  /// テスト用: 外部で構築済みの Dio を使う (http_mock_adapter 連携など)
  ApiClient.forTest(this._dio);

  static Dio _buildDefaultDio() {
    final dio = Dio(
      BaseOptions(
        baseUrl: ApiConstants.baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );
    dio.interceptors.add(LogInterceptor(responseBody: false, error: true));
    return dio;
  }

  /// Phase 2 の Interceptor が参照する。Phase 1 ではまだ未配線。
  Dio get dio => _dio;

  void setAuthToken(String token) {
    _dio.options.headers['Authorization'] = 'Bearer $token';
  }

  void clearAuthToken() {
    _dio.options.headers.remove('Authorization');
  }

  Future<Response<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) {
    return _dio.get<T>(path, queryParameters: queryParameters, options: options);
  }

  Future<Response<T>> post<T>(
    String path, {
    dynamic data,
    Options? options,
  }) {
    return _dio.post<T>(path, data: data, options: options);
  }

  Future<Response<T>> put<T>(String path, {dynamic data}) {
    return _dio.put<T>(path, data: data);
  }

  Future<Response<T>> delete<T>(String path) {
    return _dio.delete<T>(path);
  }
}
