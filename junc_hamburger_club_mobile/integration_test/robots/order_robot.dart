import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/constants/app_keys.dart';

import '../helpers/tester_extension.dart';

/// 注文完了画面 (`/order-complete/:orderId`) の操作と検証。
///
/// 注意: OrderCompleteScreen には繰り返し `AnimationController` があるため、
/// `pumpAndSettle` は使わない。固定テキストが見えたら完了とみなす。
class OrderRobot {
  OrderRobot(this.tester);
  final WidgetTester tester;

  Future<void> verifyOrderCompleted() async {
    await tester.waitForWidget(
      find.byKey(AppKeys.orderCompleteScreen),
      timeout: const Duration(seconds: 8),
      reason: '注文完了画面に遷移しない',
    );
    await tester.waitForText(
      'ご注文ありがとうございます！',
      timeout: const Duration(seconds: 4),
    );
  }

  /// 「注文番号」ラベルと orderNumber 文字列が表示されていることを確認する。
  Future<void> verifyOrderNumberShown(String expectedOrderNumber) async {
    await tester.waitForText(
      '注文番号',
      timeout: const Duration(seconds: 3),
    );
    await tester.waitForText(
      expectedOrderNumber,
      timeout: const Duration(seconds: 3),
      reason: 'OrderCompleteScreen に orderNumber=$expectedOrderNumber が表示されない',
    );
  }

  /// 「受け取り予定：HH:mm」行を確認する。pickup slot が選択された注文のみで出る。
  Future<void> verifyPickupAtShown(String hhmm) async {
    await tester.waitForText(
      '受け取り予定：$hhmm',
      timeout: const Duration(seconds: 3),
      reason: 'OrderCompleteScreen に受け取り予定 $hhmm が表示されない',
    );
  }

  /// 「注文状況を確認する」ボタンを tap し、OrderStatusScreen (AppBar title
  /// "注文状況") に遷移するまで待つ。注文ステータスの Polling は実時間なので
  /// 本 Robot では打ち切らず、画面到達だけを assert する。
  Future<void> openOrderStatusScreen() async {
    await tester.tapWhenReady(
      find.byKey(AppKeys.orderCompleteCheckStatusButton),
    );
    await tester.waitForText(
      '注文状況',
      timeout: const Duration(seconds: 5),
      reason: 'OrderStatusScreen に遷移しない',
    );
  }
}
