import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/order.dart';

import '../helpers/fixtures.dart';

void main() {
  group('Order.fromJson', () {
    test('詳細 /orders/:id (items + optionGroups なし) が解析できる', () {
      final data = loadFixtureData('order_detail.json');

      final order = Order.fromJson(data);

      expect(order.id, isNotEmpty);
      expect(order.orderNumber, isNotEmpty);
      expect(order.status, OrderStatus.received);
      expect(order.items, isNotEmpty);
      expect(order.totalAmount, greaterThan(0));
      // NOTE: 現行 Order モデルは pickupAt / updatedAt / items[].options を読まない。
      //       flutter-api-integration タスクで追加予定 (docs/flutter_api_model_diffs.md)。
    });

    test('OrderStatus.fromString: 5 状態をすべて解釈できる', () {
      expect(OrderStatus.fromString('received'), OrderStatus.received);
      expect(OrderStatus.fromString('preparing'), OrderStatus.preparing);
      expect(OrderStatus.fromString('ready'), OrderStatus.ready);
      expect(OrderStatus.fromString('completed'), OrderStatus.completed);
      expect(OrderStatus.fromString('cancelled'), OrderStatus.cancelled);
      // 未知の文字列は received にフォールバック (既存仕様)
      expect(OrderStatus.fromString('unknown'), OrderStatus.received);
    });
  });

  group('一覧 /orders (slim items with optionCount)', () {
    // 一覧フィクスチャは新しい shape (items に options は無く optionCount)。
    // 現行 Order.fromJson は options を optional として読まないので壊れない。
    // 一覧専用の OrderListItem モデルは flutter-api-integration で追加予定。
    test('現行モデルでも一覧フィクスチャの 1 件目を読み込めること (互換性確認)', () {
      final data = loadFixtureData('orders_list.json');
      final list = (data['orders'] as List).cast<Map<String, dynamic>>();

      expect(list, isNotEmpty);
      final order = Order.fromJson(list.first);

      expect(order.id, isNotEmpty);
      expect(order.items, isNotEmpty);
      // items に optionCount フィールドが含まれているが、現行 OrderItem は無視する
      // (optionCount は OrderListItemItem モデルで使う想定)
    });
  });
}
