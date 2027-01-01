import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/constants/app_keys.dart';

import '../helpers/tester_extension.dart';
import 'common.dart';

/// 登録 / ログイン画面の操作だけに責務を限定する。
/// 業務フロー (ログイン済みで商品を買う 等) はシナリオ側に書く。
class AuthRobot {
  AuthRobot(this.tester);
  final WidgetTester tester;

  Future<void> verifyLoginFormDisplayed() async {
    // login モードで表示されるボタン文言「ログイン」が出る
    await tester.waitForText('ログイン', timeout: const Duration(seconds: 5));
  }

  Future<void> switchToLogin() async {
    await tester.tapWhenReady(find.byKey(AppKeys.authModeToggleButton));
    // mode 切替後、「ログイン」ボタンが見えるまで待つ
    await verifyLoginFormDisplayed();
  }

  Future<void> enterEmail(String email) async {
    final field = _textFieldBySemanticsIdentifier('register_email_field');
    await tester.waitForWidget(field);
    await tester.enterText(field.first, email);
    await tester.pump();
  }

  Future<void> enterPassword(String password) async {
    final field = _textFieldBySemanticsIdentifier('register_password_field');
    await tester.waitForWidget(field);
    await tester.enterText(field.first, password);
    await tester.pump();
  }

  Future<void> submit() async {
    await tester.tapWhenReady(find.byKey(AppKeys.authSubmitButton));
  }

  Future<void> verifyErrorMessageShown(String fragment) async {
    await tester.waitForText(
      fragment,
      timeout: const Duration(seconds: 5),
      reason: 'ログインエラー文言 "$fragment" が表示されるはず',
    );
  }

  /// Semantics(identifier: ...) の中にある TextFormField を掴む。
  /// register / login モードどちらでも同じ identifier 名を再利用している前提。
  Finder _textFieldBySemanticsIdentifier(String id) {
    return find.descendant(
      of: findBySemanticsIdentifier(id),
      matching: find.byType(TextFormField),
    );
  }
}
