// OrderViewModel の pickupAt / loadCurrentOrder 挙動の回帰テスト。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/cart_item.dart';
import 'package:junc_hamburger_club/data/models/order.dart';
import 'package:junc_hamburger_club/data/repositories/order_repository.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/order_viewmodel.dart';

class _FakeOrderRepo implements OrderRepository {
  String? lastPickupAt;
  Order? currentOrderReturn;

  @override
  Future<Order> createOrder(
    List<CartItem> items, {
    String? notes,
    String? pickupAt,
  }) async {
    lastPickupAt = pickupAt;
    return Order(
      id: 'o1',
      orderNumber: 'JUNC-20261219-0001',
      status: OrderStatus.received,
      items: const [],
      totalAmount: 1000,
      taxAmount: 90,
      createdAt: DateTime(2026, 12, 19, 12),
      pickupAt: pickupAt != null ? DateTime.tryParse(pickupAt) : null,
    );
  }

  @override
  Future<Order?> getOrderById(String id) async => null;

  @override
  Future<Order?> getCurrentOrder() async => currentOrderReturn;

  @override
  Future<List<Order>> getOrderHistory() async => const [];
}

ProviderContainer _buildContainer(_FakeOrderRepo repo) {
  final container = ProviderContainer(overrides: [
    orderRepositoryProvider.overrideWith((_) => repo),
  ]);
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('createOrder(pickupAt) → Repository に pickupAt が渡る', () async {
    final repo = _FakeOrderRepo();
    final container = _buildContainer(repo);

    final order = await container
        .read(orderViewModelProvider.notifier)
        .createOrder(const [], pickupAt: '2026-12-19T12:30:00+09:00');

    expect(repo.lastPickupAt, '2026-12-19T12:30:00+09:00');
    expect(order?.pickupAt, isA<DateTime>());
  });

  test('loadCurrentOrder: API が null を返したら currentOrder をクリアする',
      () async {
    final repo = _FakeOrderRepo()
      ..currentOrderReturn = Order(
        id: 'prev',
        orderNumber: 'JUNC-20261219-0002',
        status: OrderStatus.preparing,
        items: const [],
        totalAmount: 0,
        taxAmount: 0,
        createdAt: DateTime(2026, 12, 19),
      );
    final container = _buildContainer(repo);

    // 1 回目: 進行中注文あり
    await container.read(orderViewModelProvider.notifier).loadCurrentOrder();
    expect(container.read(orderViewModelProvider).currentOrder?.id, 'prev');

    // 2 回目: 進行中注文が無くなった (null)
    repo.currentOrderReturn = null;
    await container.read(orderViewModelProvider.notifier).loadCurrentOrder();
    expect(container.read(orderViewModelProvider).currentOrder, isNull);
  });
}
