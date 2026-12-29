import '../models/user.dart';

/// 認証結果。`token` は accessToken 相当 (互換性のため名前は維持)。
/// Api 実装では refreshToken も発行されるが、`AuthStore` 内で管理されるため
/// ここには出さない。
typedef AuthResult = ({AppUser user, String token});

abstract class UserRepository {
  Future<AuthResult> register(String name, String email, String password);
  Future<AuthResult> login(String email, String password);
  Future<AppUser?> loadStoredUser();
  Future<void> saveUser(AppUser user, String token);
  Future<void> clearUser();

  /// PUT /users/me: 名前の更新。
  /// profileImageUrl は未対応 (UI で画像アップロードを実装する段階で拡張)。
  Future<AppUser> updateProfile({required String name});

  /// PUT /users/me/password: 現在のパスワードで本人確認し、新パスワードに変更する。
  /// サーバー側は新パスワードを最低 8 文字で validate する。
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// DELETE /users/me: アカウントの soft delete。
  /// サーバー側で is_active = 0 とし、全セッションを失効させる。
  /// 成功した呼び出し元は必ず `clearUser()` を続けて SharedPreferences /
  /// AuthStore を空にすること (セッションはサーバーで既に破棄済み)。
  Future<void> deleteAccount();

  /// POST /auth/password-reset/request: email を server に渡して token を
  /// 発行してもらう。enumeration 防止のため email 未登録でも 200 で返る。
  /// サーバが demo mode (SMTP_ENABLED!=true) のとき resetToken が返る。
  /// 本番相当では null。呼び出し元は「送信しました」とユーザに案内する。
  Future<String?> requestPasswordReset(String email);

  /// POST /auth/password-reset/confirm: token + 新パスワードを送って更新。
  /// 失敗時は ApiException (PASSWORD_RESET_TOKEN_INVALID / _EXPIRED 等)。
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  });
}
