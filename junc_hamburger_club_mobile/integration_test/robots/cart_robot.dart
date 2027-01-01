import 'package:flutter/widgets.dart' show Row;
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/constants/app_keys.dart';

import '../helpers/tester_extension.dart';
import 'common.dart';

/// カート画面 (`/cart`) の操作。
class CartRobot {
  CartRobot(this.tester);
  final WidgetTester tester;

  Future<void> verifyCartHeaderDisplayed() async {
    // CartScreen のヘッダ「🛒 カート」。他タブには出ない文字列。
    await tester.waitForText(
      '🛒 カート',
      timeout: const Duration(seconds: 6),
      reason: 'CartScreen が表示されない',
    );
  }

  Future<void> verifyEmpty() async {
    await tester.waitForText(
      'カートは空です',
      timeout: const Duration(seconds: 5),
      reason: '空カート表示が出ない',
    );
  }

  Future<void> verifyItemQuantity(String burgerId, int expected) async {
    // 該当明細に scope して数量 Text を検証する。
    //
    // CartScreen の 1 アイテムカード内には `"¥680 × 2"` (単価 × 数量) や
    // `"¥1360"` (subtotal) など、期待値 "$expected" と**部分一致する数字**が
    // 複数存在する。そのため `find.text('$expected')` を単独で使うと誤マッチする。
    //
    // 対策: inc ボタン (AppKeys.cartItemIncrement(burgerId)) を起点に親の
    // innermost Row を辿り、その Row の descendant の Text のみを見る。
    // 該当 Row は `dec / quantity Text / inc` の 3 要素だけで構成されるため、
    // 期待値の数字と一致するのは quantity Text のみ。
    final incFinder = find.byKey(AppKeys.cartItemIncrement(burgerId));
    await tester.waitForWidget(
      incFinder,
      timeout: const Duration(seconds: 3),
      reason: 'カートアイテム (burgerId=$burgerId) が見つからない',
    );
    final rowFinder = find.ancestor(
      of: incFinder,
      matching: find.byType(Row),
    );
    final qtyTextFinder = find.descendant(
      of: rowFinder.first,
      matching: find.text('$expected'),
    );
    await tester.waitForWidget(
      qtyTextFinder,
      timeout: const Duration(seconds: 3),
      reason:
          'burgerId=$burgerId の数量 $expected が qty Row 内に表示されていない',
    );
  }

  Future<void> increment(String burgerId) async {
    await tester.tapWhenReady(find.byKey(AppKeys.cartItemIncrement(burgerId)));
  }

  Future<void> decrement(String burgerId) async {
    await tester.tapWhenReady(find.byKey(AppKeys.cartItemDecrement(burgerId)));
  }

  Future<void> clearAll() async {
    await tester.tapWhenReady(find.byKey(AppKeys.cartClearAllButton));
    // 確認ダイアログを待って確定ボタンを押す
    await tester.tapWhenReady(find.byKey(AppKeys.cartClearConfirmButton));
  }

  Future<void> submitOrder() async {
    await tester.tapWhenReady(find.byKey(AppKeys.cartSubmitOrderButton));
  }

  /// `_OrderSummary` 下部の "合計" 行に表示される金額 Text を検証する。
  /// 小計 / 消費税 / 合計の 3 つの `_SummaryRow` はそれぞれ異なる金額を
  /// 表示する前提 (税率 10% のため `subtotal != tax != total`)。
  /// submit ボタンの label "注文する (¥N)" とも Text.data が異なるので
  /// `find.text('¥N')` の exact match で衝突しない。
  Future<void> verifyTotalPrice(int expected) async {
    await tester.waitForText(
      '¥$expected',
      timeout: const Duration(seconds: 3),
      reason: 'カート合計 ¥$expected が _SummaryRow に反映されない',
    );
  }

  /// 空カート時は `_EmptyCart` widget が body を置き換え、
  /// submit ボタンごと unmount される。本メソッドはボタンの非存在を検証する。
  Future<void> verifySubmitAbsent() async {
    await tester.waitForAbsent(
      find.byKey(AppKeys.cartSubmitOrderButton),
      timeout: const Duration(seconds: 2),
      reason: '空カート時は submit ボタンが非表示になるはず',
    );
  }

  /// `⏰ 受け取り時刻` セクションが描画されるまで待つ。
  Future<void> verifyPickupSectionDisplayed() async {
    await tester.waitForText(
      '⏰ 受け取り時刻',
      timeout: const Duration(seconds: 5),
      reason: 'pickup slot section が表示されない',
    );
  }

  /// `pickup_slot_HH:mm` Semantics identifier を tap する。
  /// 例: `selectPickupSlot('12:00')`。
  Future<void> selectPickupSlot(String hhmm) async {
    await tester.tapWhenReady(
      findBySemanticsIdentifier('pickup_slot_$hhmm'),
      reason: 'pickup_slot_$hhmm が見つからない / 無効化されている',
    );
  }
}
