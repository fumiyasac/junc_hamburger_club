import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/order.dart';

import '../helpers/fixtures.dart';

void main() {
  group('Order.fromJson (詳細 /orders/:id — fat shape)', () {
    test('基本フィールド + pickupAt / updatedAt を読む', () {
      final data = loadFixtureData('order_detail.json');

      final order = Order.fromJson(data);

      expect(order.id, isNotEmpty);
      expect(order.orderNumber, isNotEmpty);
      expect(order.status, OrderStatus.received);
      expect(order.items, isNotEmpty);
      expect(order.totalAmount, greaterThan(0));
      expect(order.pickupAt, isA<DateTime>());
      expect(order.updatedAt, isA<DateTime>());
    });

    test('items[].options (fat shape) を OrderItemOption のリストとして読む', () {
      final data = loadFixtureData('order_detail.json');

      final order = Order.fromJson(data);
      final firstItem = order.items.first;

      expect(firstItem.options, isNotNull);
      expect(firstItem.options!, isNotEmpty);
      final firstOption = firstItem.options!.first;
      expect(firstOption.groupName, isNotEmpty);
      expect(firstOption.optionName, isNotEmpty);
      expect(firstOption.priceDelta, isA<double>());
      // 詳細 shape では optionCount は来ない (fat 側は options[] で代替)
      expect(firstItem.optionCount, isNull);
    });

    test('OrderStatus.fromString: 5 状態をすべて解釈できる', () {
      expect(OrderStatus.fromString('received'), OrderStatus.received);
      expect(OrderStatus.fromString('preparing'), OrderStatus.preparing);
      expect(OrderStatus.fromString('ready'), OrderStatus.ready);
      expect(OrderStatus.fromString('completed'), OrderStatus.completed);
      expect(OrderStatus.fromString('cancelled'), OrderStatus.cancelled);
      expect(OrderStatus.fromString('unknown'), OrderStatus.received);
    });
  });

  group('Order.fromJson (一覧 /orders — slim shape)', () {
    test('items[].optionCount を読み、options は null のまま', () {
      final data = loadFixtureData('orders_list.json');
      final list = (data['orders'] as List).cast<Map<String, dynamic>>();

      expect(list, isNotEmpty);
      final order = Order.fromJson(list.first);

      expect(order.pickupAt, isA<DateTime>());
      expect(order.updatedAt, isA<DateTime>());
      final firstItem = order.items.first;
      expect(firstItem.optionCount, isNotNull);
      expect(firstItem.optionCount!, greaterThanOrEqualTo(0));
      expect(firstItem.options, isNull);
    });
  });
}
