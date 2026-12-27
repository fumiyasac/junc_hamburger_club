// docs/flutter_auth_guide.md の Interceptor 設計をコード化。
//   - リクエスト前: Bearer accessToken 付与 (/auth/refresh 自身は除外)
//   - TOKEN_EXPIRED / TOKEN_MISSING 401 → /auth/refresh を 1 回だけ
//     (mutex で多重防止) → 元 req 再送
//     * TOKEN_MISSING はアプリ再起動直後に accessToken (メモリのみ) が
//       null で header が送られないケースで発生する。refreshToken が
//       secure storage に残っていれば自動復元できるのでここで扱う。
//   - TOKEN_INVALID / TOKEN_REUSE_DETECTED / USER_DEACTIVATED → ログイン画面強制

import 'package:dio/dio.dart';

import 'api_exception.dart';
import 'auth_store.dart';
import 'error_mapping.dart';

class AuthInterceptor extends Interceptor {
  final Dio _dio;
  final AuthStore _store;

  /// 並列 401 で refresh が重複発火しないよう、同じ Future を共有する mutex。
  /// docs/flutter_auth_guide.md §多重リフレッシュ防止 のレイヤ A に相当。
  Future<_RefreshResult>? _pendingRefresh;

  AuthInterceptor(this._dio, this._store);

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    // /auth/refresh 自身にはアクセストークンを付与しない
    if (options.path.endsWith('/auth/refresh')) {
      return handler.next(options);
    }
    final token = _store.readAccessToken();
    if (token != null) {
      options.headers['Authorization'] = 'Bearer $token';
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final res = err.response;
    if (res?.statusCode != 401) return handler.next(err);

    final data = res?.data;
    final code = data is Map<String, dynamic>
        ? (data['error'] is Map<String, dynamic>
            ? (data['error'] as Map<String, dynamic>)['code'] as String?
            : null)
        : null;

    // Refresh 可能なのは TOKEN_EXPIRED / TOKEN_MISSING。それ以外の 401 は即サインアウト。
    if (code != 'TOKEN_EXPIRED' && code != 'TOKEN_MISSING') {
      if (code == 'TOKEN_INVALID' ||
          code == 'TOKEN_REUSE_DETECTED' ||
          code == 'USER_DEACTIVATED') {
        await _store.clear();
        _store.onSignOut?.call();
      }
      return handler.next(err);
    }

    try {
      final result = await _refreshOnce();
      // 元リクエストを新しいアクセストークンで再送
      final req = err.requestOptions;
      req.headers['Authorization'] = 'Bearer ${result.accessToken}';
      final retried = await _dio.fetch(req);
      return handler.resolve(retried);
    } on ApiException catch (e) {
      // refresh 自体が失敗 → サインアウト
      await _store.clear();
      _store.onSignOut?.call();
      return handler.reject(
        DioException(requestOptions: err.requestOptions, error: e),
      );
    }
  }

  /// 並列 401 が来ても `_pendingRefresh` を共有して refresh は 1 回だけ発火する。
  Future<_RefreshResult> _refreshOnce() async {
    _pendingRefresh ??= _doRefresh();
    try {
      return await _pendingRefresh!;
    } finally {
      _pendingRefresh = null;
    }
  }

  Future<_RefreshResult> _doRefresh() async {
    final refresh = await _store.readRefreshToken();
    if (refresh == null) {
      throw const TokenInvalidException('リフレッシュトークンがありません');
    }
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/auth/refresh',
        data: {'refreshToken': refresh},
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      final access = data['accessToken'] as String;
      final newRefresh = data['refreshToken'] as String;
      await _store.writeTokens(access, newRefresh);
      return _RefreshResult(access);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}

class _RefreshResult {
  final String accessToken;
  const _RefreshResult(this.accessToken);
}
