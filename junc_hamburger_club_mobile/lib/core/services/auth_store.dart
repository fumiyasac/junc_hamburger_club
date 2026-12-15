import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 認証トークンの保持。
///
/// - `accessToken`: TTL 15 分 → **メモリのみ**。プロセス終了で消える
/// - `refreshToken`: TTL 30 日 → **flutter_secure_storage** (OS キーチェーン)
/// - `onSignOut`: Interceptor が強制サインアウトを要求したときに呼ばれる
///
/// 参照: `docs/flutter_auth_guide.md` §保存場所
///
/// SharedPreferences には **決して refreshToken を書かない** (暗号化なし)。
class AuthStore {
  static const _refreshKey = 'junc.refreshToken';

  final FlutterSecureStorage _secure;
  String? _accessToken;

  /// Interceptor から呼ばれるサインアウトコールバック。
  /// UI 層 (ルーター) が購読してログイン画面へ遷移させる。
  void Function()? onSignOut;

  AuthStore({FlutterSecureStorage? secure})
      : _secure = secure ?? const FlutterSecureStorage();

  /// メモリ保持の accessToken を同期で返す (Interceptor の onRequest で使う)。
  String? readAccessToken() => _accessToken;

  void writeAccessToken(String token) {
    _accessToken = token;
  }

  Future<String?> readRefreshToken() => _secure.read(key: _refreshKey);

  Future<void> writeRefreshToken(String token) =>
      _secure.write(key: _refreshKey, value: token);

  /// 新しい access + refresh のペアを同時に書き換える (refresh ローテーション用)。
  Future<void> writeTokens(String access, String refresh) async {
    _accessToken = access;
    await _secure.write(key: _refreshKey, value: refresh);
  }

  Future<void> clear() async {
    _accessToken = null;
    await _secure.delete(key: _refreshKey);
  }
}
