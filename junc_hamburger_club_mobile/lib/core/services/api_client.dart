import 'package:dio/dio.dart';
import '../constants/api_constants.dart';
import 'auth_interceptor.dart';
import 'auth_store.dart';

/// Dio の薄いラッパー。
///
/// - Repository の Api 実装は **相対パス** (`/burgers` 等) で呼ぶ
/// - `AuthStore` を渡すと `AuthInterceptor` が自動登録され、
///   accessToken 付与 + 401 自動 refresh が有効になる
/// - テストでは `ApiClient.forTest(dio)` で http_mock_adapter 付き Dio を差し替え
class ApiClient {
  final Dio _dio;

  ApiClient({AuthStore? authStore}) : _dio = _buildDefaultDio() {
    if (authStore != null) {
      _dio.interceptors.add(AuthInterceptor(_dio, authStore));
    }
  }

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

  Dio get dio => _dio;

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
