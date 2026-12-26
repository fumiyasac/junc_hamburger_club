import '../models/cart_item.dart';
import '../models/order.dart';
import 'order_repository.dart';

class MockOrderRepository implements OrderRepository {
  final List<Order> _orders = [];
  int _orderCounter = 1000;

  @override
  Future<Order> createOrder(
    List<CartItem> items, {
    String? notes,
    String? pickupAt,
  }) async {
    await Future.delayed(const Duration(milliseconds: 800));

    _orderCounter++;
    final subtotal = items.fold(0.0, (sum, item) => sum + item.subtotal);
    final tax = subtotal * 0.1;
    final total = subtotal + tax;

    final orderItems = items
        .map(
          (i) => OrderItem(
            id: '${i.id}_oi',
            burgerId: i.burgerId,
            burgerName: i.burgerName,
            burgerImageUrl: i.burgerImageUrl,
            quantity: i.quantity,
            unitPrice: i.burgerPrice,
            subtotal: i.subtotal,
          ),
        )
        .toList();

    final order = Order(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      orderNumber: '#$_orderCounter',
      status: OrderStatus.received,
      items: orderItems,
      totalAmount: total,
      taxAmount: tax,
      createdAt: DateTime.now(),
      pickupAt: pickupAt != null ? DateTime.tryParse(pickupAt) : null,
      estimatedReadyAt: DateTime.now().add(const Duration(minutes: 15)),
      notes: notes,
    );

    _orders.add(order);
    return order;
  }

  @override
  Future<Order?> getOrderById(String id) async {
    try {
      final order = _orders.firstWhere((o) => o.id == id);
      return _withSimulatedStatus(order);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<Order?> getCurrentOrder() async {
    try {
      final order = _orders.lastWhere(
        (o) =>
            o.status != OrderStatus.completed &&
            o.status != OrderStatus.cancelled,
      );
      return _withSimulatedStatus(order);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<Order>> getOrderHistory() async {
    return _orders.map(_withSimulatedStatus).toList().reversed.toList();
  }

  @override
  Future<Order> cancelOrder(String id) async {
    await Future.delayed(const Duration(milliseconds: 500));
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx == -1) {
      throw Exception('注文が見つかりません');
    }
    // user-api と挙動を合わせて `received` 以外はキャンセル不可とする
    final current = _withSimulatedStatus(_orders[idx]);
    if (current.status != OrderStatus.received) {
      throw Exception('この注文はキャンセルできない状態です');
    }
    final cancelled = _orders[idx].copyWith(status: OrderStatus.cancelled);
    _orders[idx] = cancelled;
    return cancelled;
  }

  Order _withSimulatedStatus(Order order) {
    // 一度 cancelled になった注文は時系列シミュレーションから除外する
    if (order.status == OrderStatus.cancelled) {
      return order;
    }
    final elapsed = DateTime.now().difference(order.createdAt);
    OrderStatus status;

    if (elapsed.inSeconds < 15) {
      status = OrderStatus.received;
    } else if (elapsed.inSeconds < 40) {
      status = OrderStatus.preparing;
    } else if (elapsed.inSeconds < 60) {
      status = OrderStatus.ready;
    } else {
      status = OrderStatus.completed;
    }

    return order.copyWith(status: status);
  }
}
