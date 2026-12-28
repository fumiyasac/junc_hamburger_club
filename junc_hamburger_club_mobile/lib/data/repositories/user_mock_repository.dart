import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user.dart';
import 'user_repository.dart';

class MockUserRepository implements UserRepository {
  static const _userKey = 'user_data';
  static const _tokenKey = 'auth_token';

  final List<_StoredUser> _registeredUsers = [];

  @override
  Future<AuthResult> register(
    String name,
    String email,
    String password,
  ) async {
    await Future.delayed(const Duration(milliseconds: 800));

    if (_registeredUsers.any((u) => u.email == email)) {
      throw Exception('このメールアドレスは既に登録されています');
    }

    final user = AppUser(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      name: name,
      email: email,
      createdAt: DateTime.now(),
    );
    final token = 'mock_token_${user.id}';

    _registeredUsers.add(_StoredUser(
      id: user.id,
      name: name,
      email: email,
      passwordHash: password,
      token: token,
    ));

    return (user: user, token: token);
  }

  @override
  Future<AuthResult> login(String email, String password) async {
    await Future.delayed(const Duration(milliseconds: 600));

    final stored = _registeredUsers.where((u) => u.email == email).firstOrNull;
    if (stored == null || stored.passwordHash != password) {
      throw Exception('メールアドレスまたはパスワードが正しくありません');
    }

    final user = AppUser(
      id: stored.id,
      name: stored.name,
      email: stored.email,
      createdAt: DateTime.now(),
    );

    return (user: user, token: stored.token);
  }

  @override
  Future<AppUser?> loadStoredUser() async {
    final prefs = await SharedPreferences.getInstance();
    final userData = prefs.getString(_userKey);
    if (userData == null) return null;
    try {
      return AppUser.fromJson(jsonDecode(userData) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> saveUser(AppUser user, String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(user.toJson()));
    await prefs.setString(_tokenKey, token);
  }

  @override
  Future<void> clearUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    await prefs.remove(_tokenKey);
    // 検索履歴もログアウト時に消す (他人が端末を触るシナリオ対策)
    await prefs.remove('junc.searchHistory');
  }

  /// Mock: 現在ログイン中の user (シンプルな SharedPreferences キャッシュ) の
  /// name を更新した AppUser を返す。実在ユーザー一覧側は更新しないので
  /// 再ログイン時には初期値に戻る (本実装は実 API を正とする前提)。
  @override
  Future<AppUser> updateProfile({required String name}) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final current = await loadStoredUser();
    final updated = (current ??
            AppUser(
              id: '0',
              name: name,
              email: 'mock@example.com',
              createdAt: DateTime.now(),
            ))
        .copyWith(name: name);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_userKey, jsonEncode(updated.toJson()));
    return updated;
  }

  /// Mock: 現在のパスワードが登録済み user のものと一致すれば成功。
  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await Future.delayed(const Duration(milliseconds: 400));
    final current = await loadStoredUser();
    if (current == null) {
      throw Exception('ログインしていません');
    }
    final stored =
        _registeredUsers.where((u) => u.email == current.email).firstOrNull;
    if (stored == null || stored.passwordHash != currentPassword) {
      throw Exception('現在のパスワードが正しくありません');
    }
    // シンプルに置き換え (本実装は実 API を正とする前提)
    final idx = _registeredUsers.indexOf(stored);
    _registeredUsers[idx] = _StoredUser(
      id: stored.id,
      name: stored.name,
      email: stored.email,
      passwordHash: newPassword,
      token: stored.token,
    );
  }

  @override
  Future<void> deleteAccount() async {
    await Future.delayed(const Duration(milliseconds: 400));
    final current = await loadStoredUser();
    if (current == null) {
      throw Exception('ログインしていません');
    }
    // 登録一覧からも削除 (本実装は実 API を正とする前提の mock)
    _registeredUsers.removeWhere((u) => u.email == current.email);
  }

  @override
  Future<String?> requestPasswordReset(String email) async {
    await Future.delayed(const Duration(milliseconds: 150));
    // Mock では「常に demo 相当」の token を返して UI 検証を可能にする。
    // 存在しない email でもサーバの enumeration 防止挙動に合わせて null は返さず
    // ダミー token を返す (UI 的には同じ画面遷移になるので問題なし)。
    return 'mock-reset-token-${DateTime.now().millisecondsSinceEpoch}';
  }

  @override
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    // Mock では常に成功。実 API では token 検証 + パスワード更新 + 全
    // セッション失効が走る。
  }
}

class _StoredUser {
  final String id;
  final String name;
  final String email;
  final String passwordHash;
  final String token;

  const _StoredUser({
    required this.id,
    required this.name,
    required this.email,
    required this.passwordHash,
    required this.token,
  });
}
