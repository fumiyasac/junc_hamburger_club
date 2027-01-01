import 'package:junc_hamburger_club/data/models/user.dart';

/// 認証に使う固定ユーザー。日時は固定値 (2026-01-01 JST) にして実行時刻に依存させない。
abstract final class AuthFixture {
  AuthFixture._();

  static final DateTime _fixedCreatedAt = DateTime.utc(2026, 1, 1);

  static final AppUser registeredUser = AppUser(
    id: 'user-1',
    name: 'E2E Tester',
    email: 'e2e-tester@example.com',
    createdAt: _fixedCreatedAt,
  );

  static const String accessToken = 'test-access-token';
  static const String refreshToken = 'test-refresh-token';

  static const String validPassword = 'test1234';
  static const String invalidPassword = 'wrong-password';
}
