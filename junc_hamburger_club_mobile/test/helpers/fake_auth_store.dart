import 'package:junc_hamburger_club/core/services/auth_store.dart';

/// テスト用の AuthStore。flutter_secure_storage を使わず全てメモリ保持。
class FakeAuthStore implements AuthStore {
  String? _access;
  String? _refresh;

  @override
  void Function()? onSignOut;

  int signOutCalled = 0;

  FakeAuthStore({String? access, String? refresh})
      : _access = access,
        _refresh = refresh {
    onSignOut = () => signOutCalled++;
  }

  @override
  String? readAccessToken() => _access;

  @override
  void writeAccessToken(String token) => _access = token;

  @override
  Future<String?> readRefreshToken() async => _refresh;

  @override
  Future<void> writeRefreshToken(String token) async => _refresh = token;

  @override
  Future<void> writeTokens(String access, String refresh) async {
    _access = access;
    _refresh = refresh;
  }

  @override
  Future<void> clear() async {
    _access = null;
    _refresh = null;
  }
}
