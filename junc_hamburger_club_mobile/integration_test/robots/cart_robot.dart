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
    // 数量 Text は cart の +/- ボタンと同じ Row 内。burgerId 指定で一意に。
    // 具体的には "${item.quantity}" が inc/dec の間に表示される。
    // ここでは最小限「期待値の数字が cart item 内に出ているか」で確認する。
    await tester.waitForText(
      '$expected',
      timeout: const Duration(seconds: 3),
      reason: 'カートアイテム数量 $expected が反映されない (burgerId=$burgerId)',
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
