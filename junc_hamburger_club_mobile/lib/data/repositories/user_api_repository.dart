import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/auth_store.dart';
import '../../core/services/error_mapping.dart';
import '../models/user.dart';
import 'user_repository.dart';

/// user-api 経由の認証 Repository。
///
/// - `login` / `register`: `POST /auth/login` / `/auth/register` を叩き、
///   レスポンスの accessToken / refreshToken を `AuthStore` に保存する
/// - `saveUser` / `loadStoredUser` / `clearUser`: UI の初期描画高速化のための
///   user 情報キャッシュ (SharedPreferences)。トークン本体は AuthStore 側
/// - エラーは `ApiException` サブクラスに変換して投げる
///   (Mock 版は `Exception(String)` を投げるので UI 側は差分を吸収する想定)
class ApiUserRepository implements UserRepository {
  static const _userKey = 'user_data';

  final ApiClient _client;
  final AuthStore _store;

  ApiUserRepository(this._client, this._store);

  @override
  Future<AuthResult> register(
    String name,
    String email,
    String password,
  ) async {
    try {
      final res = await _client.post<Map<String, dynamic>>(
        ApiConstants.register,
        data: {'name': name, 'email': email, 'password': password},
      );
      return _applyAuthResponse(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<AuthResult> login(String email, String password) async {
    try {
      final res = await _client.post<Map<String, dynamic>>(
        ApiConstants.login,
        data: {'email': email, 'password': password},
      );
      return _applyAuthResponse(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  /// `/auth/login` と `/auth/register` 共通の処理:
  /// - AuthStore に access + refresh を保存
  /// - 返り値は UI 用に `(user, accessToken)` を返す
  AuthResult _applyAuthResponse(Map<String, dynamic> data) {
    final access = data['accessToken'] as String;
    final refresh = data['refreshToken'] as String;
    final user = AppUser.fromJson(data['user'] as Map<String, dynamic>);
    _store.writeAccessToken(access);
    // refresh の書き込みは fire-and-forget にせず、呼び出し元が await して良いが
    // AuthResult 自体が Future なのでここで await する。
    // (void Future だと戻せないため unawaited を避ける)
    _store.writeRefreshToken(refresh);
    return (user: user, token: access);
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
    // accessToken の永続化はしない (メモリのみ)。AuthStore に既に書いている。
  }

  @override
  Future<void> clearUser() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_userKey);
    // 検索履歴もログアウト時に消す (他人が端末を触るシナリオで
    // 検索キーワードが残らないように)。キーは SearchHistoryService 側の
    // 定数と揃える必要があるが、循環依存を避けるため直接 remove する
    await prefs.remove('junc.searchHistory');
    await _store.clear();
  }

  @override
  Future<AppUser> updateProfile({required String name}) async {
    try {
      final res = await _client.put<Map<String, dynamic>>(
        ApiConstants.me,
        data: {'name': name},
      );
      final user = AppUser.fromJson(res.data!['data'] as Map<String, dynamic>);
      // user キャッシュも更新しておく (再ログインまで持ち越す)
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userKey, jsonEncode(user.toJson()));
      return user;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    try {
      await _client.put<Map<String, dynamic>>(
        '${ApiConstants.me}/password',
        data: {
          'currentPassword': currentPassword,
          'newPassword': newPassword,
        },
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> deleteAccount() async {
    try {
      await _client.delete<Map<String, dynamic>>(ApiConstants.me);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<String?> requestPasswordReset(String email) async {
    try {
      final res = await _client.post<Map<String, dynamic>>(
        '/auth/password-reset/request',
        data: {'email': email},
      );
      final data = res.data!['data'] as Map<String, dynamic>?;
      // demo mode (SMTP_ENABLED!=true) のとき resetToken が返る。
      // 本番相当では null が返り、呼び出し元はメール案内に倒す。
      return data?['resetToken'] as String?;
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async {
    try {
      await _client.post<Map<String, dynamic>>(
        '/auth/password-reset/confirm',
        data: {'token': token, 'newPassword': newPassword},
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
