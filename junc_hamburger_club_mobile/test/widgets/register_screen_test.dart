// RegisterScreen の Widget テスト。
//
// **Maestro 代替** の重要ポイント:
//   - `invalid_email.yaml` → "email format validator"
//   - `short_password.yaml` → "password length validator"
//   - `password_mismatch.yaml` → "password == confirmPassword validator"
//   - `duplicate_registration.yaml` → "重複メール submit → エラー表示"
//   - `wrong_password_login.yaml` → "login モード submit → 認証エラー表示"
//
// Validator は `RegisterScreen._InputField` 内の inline closure で定義されており、
// 自由関数として切り出されていない。そのため **Widget レベルでのテスト** が
// 唯一の網羅手段となる (Unit Test では到達できない)。
//
// 独立性方針:
//   - 各 testWidgets は _pumpScreen() で**毎回新規**に ProviderScope を組む。
//     Fake UserRepository もテストごとに new する。
//   - `pumpAndSettle` は使わない (Shimmer / Timer 等の影響を回避するため、
//     本 PoC 全体のポリシーに合わせる)。
//   - 固定時間待機は使わない。form submit の失敗は同期的に state に反映されるため、
//     pump() 1 回で描画できる前提。

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/constants/app_keys.dart';
import 'package:junc_hamburger_club/data/models/user.dart';
import 'package:junc_hamburger_club/data/repositories/user_repository.dart';
import 'package:junc_hamburger_club/presentation/screens/onboarding/register_screen.dart';
import 'package:junc_hamburger_club/providers/providers.dart';

/// 本 Widget テスト専用の Fake。
/// `integration_test/fakes/fake_repositories.dart` の FakeUserRepository は
/// 別パッケージ扱い (= test/ から import できない) のため、ここでは最小機能だけを
/// 持つ別インスタンスを定義する。重複はローカルに閉じているため許容する。
class _FakeUserRepository implements UserRepository {
  _FakeUserRepository({this.registerException, this.loginException});
  final Object? registerException;
  final Object? loginException;

  @override
  Future<AuthResult> register(String name, String email, String password) async {
    if (registerException != null) throw registerException!;
    final user = AppUser(
      id: '1',
      name: name,
      email: email,
      createdAt: DateTime.utc(2026, 1, 1),
    );
    return (user: user, token: 'tkn');
  }

  @override
  Future<AuthResult> login(String email, String password) async {
    if (loginException != null) throw loginException!;
    throw UnimplementedError();
  }

  @override
  Future<AppUser?> loadStoredUser() async => null;
  @override
  Future<void> saveUser(AppUser user, String token) async {}
  @override
  Future<void> clearUser() async {}
  @override
  Future<AppUser> updateProfile({required String name}) async =>
      throw UnimplementedError();
  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}
  @override
  Future<void> deleteAccount() async {}
  @override
  Future<String?> requestPasswordReset(String email) async => null;
  @override
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async {}
}

Future<void> _pumpScreen(
  WidgetTester tester, {
  UserRepository? fakeRepo,
}) async {
  final repo = fakeRepo ?? _FakeUserRepository();
  // register screen は縦に長い (フォーム 4 項目 + ボタン + リンク) ため、
  // flutter_test のデフォルトサーフェス 800x600 では submit ボタンが
  // 画面外になり tap が hit しない。1200x2400 まで広げて縦スクロール不要にする。
  // addTearDown でテストごとにリセットし状態共有を避ける。
  await tester.binding.setSurfaceSize(const Size(1200, 2400));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        userRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MaterialApp(home: RegisterScreen()),
    ),
  );
  // initState / 初期描画。pumpAndSettle は使わない。
  await tester.pump();
}

/// Register / Login モードで、順に表示されている TextFormField を index で取得する。
/// register モード: [name, email, password, confirmPassword]
/// login モード:    [email, password]
Finder _textFieldAt(int index) => find.byType(TextFormField).at(index);

void main() {
  group('RegisterScreen validator (form.validate で発火)', () {
    testWidgets('invalid email: @ を含まない入力で "正しいメールアドレスを入力してください"',
        (tester) async {
      await _pumpScreen(tester);

      // register モード: name(0) / email(1) / password(2) / confirm(3)
      await tester.enterText(_textFieldAt(0), '山田太郎');
      await tester.enterText(_textFieldAt(1), 'invalid-email');
      await tester.enterText(_textFieldAt(2), 'password123');
      await tester.enterText(_textFieldAt(3), 'password123');
      await tester.pump();

      await tester.tap(find.byKey(AppKeys.authSubmitButton));
      await tester.pump();

      expect(find.text('正しいメールアドレスを入力してください'), findsOneWidget);
    });

    testWidgets('short password: 7 文字で "8文字以上で入力してください"', (tester) async {
      await _pumpScreen(tester);

      await tester.enterText(_textFieldAt(0), '山田太郎');
      await tester.enterText(_textFieldAt(1), 'ok@example.com');
      await tester.enterText(_textFieldAt(2), '7chars1'); // 7 文字
      await tester.enterText(_textFieldAt(3), '7chars1');
      await tester.pump();

      await tester.tap(find.byKey(AppKeys.authSubmitButton));
      await tester.pump();

      expect(find.text('8文字以上で入力してください'), findsOneWidget);
    });

    testWidgets('password mismatch: confirm が異なるなら "パスワードが一致しません"',
        (tester) async {
      await _pumpScreen(tester);

      await tester.enterText(_textFieldAt(0), '山田太郎');
      await tester.enterText(_textFieldAt(1), 'ok@example.com');
      await tester.enterText(_textFieldAt(2), 'password123');
      await tester.enterText(_textFieldAt(3), 'different1');
      await tester.pump();

      await tester.tap(find.byKey(AppKeys.authSubmitButton));
      await tester.pump();

      expect(find.text('パスワードが一致しません'), findsOneWidget);
    });
  });

  group('RegisterScreen エラー表示 (Repository が例外を投げた場合)', () {
    testWidgets('duplicate registration: Fake repo の例外文言が画面に表示される',
        (tester) async {
      await _pumpScreen(
        tester,
        fakeRepo: _FakeUserRepository(
          registerException: Exception('このメールアドレスは既に登録されています'),
        ),
      );

      await tester.enterText(_textFieldAt(0), '山田太郎');
      await tester.enterText(_textFieldAt(1), 'dup@example.com');
      await tester.enterText(_textFieldAt(2), 'password123');
      await tester.enterText(_textFieldAt(3), 'password123');
      await tester.pump();

      await tester.tap(find.byKey(AppKeys.authSubmitButton));
      // _submit は async: isLoading=true → repo.register throw → catch で
      // _errorMessage セット → 再描画。pump 複数回で finally まで回収する
      // (pumpAndSettle はローディング等の要因で使わない)。
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));

      expect(find.text('このメールアドレスは既に登録されています'), findsOneWidget);
    });

    testWidgets('wrong password login: login モードで認証エラー文言が表示される',
        (tester) async {
      await _pumpScreen(
        tester,
        fakeRepo: _FakeUserRepository(
          loginException:
              Exception('メールアドレスまたはパスワードが正しくありません'),
        ),
      );

      // register → login モードに切替
      await tester.tap(find.byKey(AppKeys.authModeToggleButton));
      await tester.pump();

      // login モードは [email, password] の 2 フィールド。
      await tester.enterText(_textFieldAt(0), 'ok@example.com');
      await tester.enterText(_textFieldAt(1), 'wrongpassword1');
      await tester.pump();

      await tester.tap(find.byKey(AppKeys.authSubmitButton));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 10));

      expect(
          find.text('メールアドレスまたはパスワードが正しくありません'), findsOneWidget);
    });
  });
}
