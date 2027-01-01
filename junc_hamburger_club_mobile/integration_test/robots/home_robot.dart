import 'package:flutter/foundation.dart' show ValueKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/constants/app_keys.dart';

import '../helpers/tester_extension.dart';

/// ホーム画面 (`/home`) の操作。カート/マイページ等のタブ遷移は MainShell の
/// ボトムナビ経由で行うため、BottomNavigationBar のアイコン tap も扱う。
class HomeRobot {
  HomeRobot(this.tester);
  final WidgetTester tester;

  /// 人気バーガー grid の最初の BurgerCard が描画されるまで待つ。
  Future<void> verifyHomeDisplayed() async {
    // 人気バーガー枠のヘッダ (絵文字 + テキスト) のうち、安定している文字列を待つ。
    // "人気のメニュー" / "🔥" など複数候補あり得るので、カード Key が 1 枚でも
    // 現れたことで "home が ready" と判定する。
    await tester.waitForWidget(
      find.byWidgetPredicate((w) {
        final key = w.key;
        if (key is! ValueKey<String>) return false;
        return key.value.startsWith('burger_card_');
      }),
      timeout: const Duration(seconds: 8),
      reason: 'HomeScreen の BurgerCard が描画されない',
    );
  }

  /// 指定 ID の BurgerCard を tap して /burger/:id に遷移する。
  Future<void> openBurger(String burgerId) async {
    await tester.tapWhenReady(find.byKey(AppKeys.burgerCard(burgerId)));
  }

  /// ボトムナビの「カート」タブを tap。
  /// text ベースで掴む (MainShell に Semantics 無しのため)。
  Future<void> openCart() async {
    await tester.tapWhenReady(find.text('カート'));
  }

  /// ボトムナビの「マイページ」タブを tap。
  Future<void> openMyPage() async {
    await tester.tapWhenReady(find.text('マイページ'));
  }
}
