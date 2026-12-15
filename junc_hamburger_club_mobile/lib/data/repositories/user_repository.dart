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
}
