// OrderStatusNotifier の挙動検証。
// 初回観測 (previous=null) は発火しない、ステータス変化のみ state を更新する、
// consume() / reset() で state を空に戻せること。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/services/order_status_notifier.dart';
import 'package:junc_hamburger_club/data/models/order.dart';

Order _order(OrderStatus status, {String id = 'o1'}) => Order(
      id: id,
      orderNumber: 'JUNC-20261224-0001',
      status: status,
      items: const [],
      totalAmount: 0,
      taxAmount: 0,
      createdAt: DateTime(2026, 12, 24, 12),
    );

void main() {
  test('初回観測 (previous=null) ではイベント発火しない', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container
        .read(orderStatusNotifierProvider.notifier)
        .notify(_order(OrderStatus.received));

    expect(container.read(orderStatusNotifierProvider), isNull);
  });

  test('同じステータスを再度 notify してもイベント発火しない', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final n = container.read(orderStatusNotifierProvider.notifier);

    n.notify(_order(OrderStatus.received));
    n.notify(_order(OrderStatus.received));

    expect(container.read(orderStatusNotifierProvider), isNull);
  });

  test('ステータスが変化したら isRealTransition のイベントが発火する', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final n = container.read(orderStatusNotifierProvider.notifier);

    n.notify(_order(OrderStatus.received));
    n.notify(_order(OrderStatus.preparing));

    final event = container.read(orderStatusNotifierProvider);
    expect(event, isNotNull);
    expect(event!.previous, OrderStatus.received);
    expect(event.current, OrderStatus.preparing);
    expect(event.isRealTransition, isTrue);
  });

  test('consume() で state をクリアできる', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final n = container.read(orderStatusNotifierProvider.notifier);

    n.notify(_order(OrderStatus.received));
    n.notify(_order(OrderStatus.preparing));
    expect(container.read(orderStatusNotifierProvider), isNotNull);

    n.consume();
    expect(container.read(orderStatusNotifierProvider), isNull);
  });

  test('別注文 (別 id) は独立して追跡される', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final n = container.read(orderStatusNotifierProvider.notifier);

    n.notify(_order(OrderStatus.received, id: 'A'));
    n.notify(_order(OrderStatus.received, id: 'B'));
    // どちらも初回観測なのでイベントは発火しない
    expect(container.read(orderStatusNotifierProvider), isNull);

    // A だけ変化
    n.notify(_order(OrderStatus.preparing, id: 'A'));
    final event = container.read(orderStatusNotifierProvider);
    expect(event?.order.id, 'A');
    expect(event?.current, OrderStatus.preparing);
  });
}
