import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/constants/app_keys.dart';

import '../helpers/tester_extension.dart';

/// マイページ画面 (`/mypage`) の操作と検証。
class MypageRobot {
  MypageRobot(this.tester);
  final WidgetTester tester;

  /// マイページ到達の確認 (プロフィールセクション)。
  Future<void> verifyDisplayed() async {
    await tester.waitForText(
      '👤 マイページ',
      timeout: const Duration(seconds: 6),
      reason: 'MypageScreen のヘッダが描画されない',
    );
  }

  /// プロフィールカードに user の名前が表示されるのを確認。
  Future<void> verifyUserNameShown(String name) async {
    await tester.waitForText(
      name,
      timeout: const Duration(seconds: 3),
      reason: 'プロフィールカードに name=$name が表示されない',
    );
  }

  /// 注文履歴セクションのヘッダ描画確認。
  Future<void> verifyOrderHistorySectionShown() async {
    await tester.waitForText(
      '📋 注文履歴',
      timeout: const Duration(seconds: 3),
      reason: '注文履歴セクションが描画されない',
    );
  }

  /// ログアウト確定フロー: ボタン tap → 確認ダイアログ → 確定ボタン tap。
  /// 本フロー終了後、router.redirect が /onboarding に遷移させる。
  Future<void> signOut() async {
    await tester.tapWhenReady(find.byKey(AppKeys.mypageSignOutButton));
    // 確認ダイアログの本文は長文 + 変わりやすいので、
    // 「ダイアログの確定ボタン Key が hitTestable になる」ことで
    // ダイアログ open を間接的に確認する。
    await tester.tapWhenReady(find.byKey(AppKeys.mypageSignOutConfirmButton));
  }
}
