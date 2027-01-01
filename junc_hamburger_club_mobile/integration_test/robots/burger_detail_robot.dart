import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/constants/app_keys.dart';

import '../helpers/tester_extension.dart';

/// バーガー詳細画面 (`/burger/:id`) の操作。
class BurgerDetailRobot {
  BurgerDetailRobot(this.tester);
  final WidgetTester tester;

  /// バーガー名が表示されるまで待つ (画面到達の確認)。
  Future<void> verifyDisplayed(String burgerName) async {
    await tester.waitForText(
      burgerName,
      timeout: const Duration(seconds: 6),
      reason: 'BurgerDetailScreen の商品名 "$burgerName" が表示されない',
    );
  }

  /// 「カートに入れる」ボタンを tap。
  Future<void> addToCart() async {
    await tester.tapWhenReady(find.byKey(AppKeys.burgerDetailAddToCartButton));
  }

  /// オプション項目を名前で tap (text ベース)。
  /// 複数グループに同じ option 名があるケースは、本 PoC では考慮しない
  /// (BurgerFixture では全 option 名が unique)。
  Future<void> selectOption(String optionName) async {
    await tester.tapWhenReady(find.text(optionName));
  }

  /// 「カートに入れる ¥XXX」ボタンの合計金額表示をテキストで確認する。
  /// 例: 1430 → `カートに入れる ¥1430`
  Future<void> verifyAddToCartPrice(int totalPrice) async {
    await tester.waitForText(
      'カートに入れる ¥$totalPrice',
      timeout: const Duration(seconds: 4),
      reason: 'オプション選択後の合計 ¥$totalPrice がボタンに反映されない',
    );
  }

  /// 売切トッピングが存在することを確認。IT-005 でのみ使う。
  Future<void> verifySoldOutShown() async {
    await tester.waitForText('売切', timeout: const Duration(seconds: 2));
  }
}
