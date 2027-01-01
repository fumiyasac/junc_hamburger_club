import 'package:junc_hamburger_club/data/models/cart_item.dart';
import 'package:junc_hamburger_club/data/models/order.dart';

/// 注文 fixture。createdAt / orderNumber は決定論的に組み立てる。
///
/// 金額は入力の items から合成する (サーバー再計算と同一ロジック)。
abstract final class OrderFixture {
  OrderFixture._();

  static const double _taxRate = 0.10;
  static final DateTime _fixedCreatedAt = DateTime.utc(2026, 1, 1, 12);

  /// `received` ステータスの新規注文を作る。PoC IT-003 で使用。
  static Order received({
    required String id,
    required String orderNumber,
    required List<CartItem> items,
    String? pickupAt,
  }) {
    final subtotal = items.fold<double>(0, (sum, i) => sum + i.subtotal);
    final tax = subtotal * _taxRate;
    final total = subtotal + tax;
    final orderItems = items
        .map((ci) => OrderItem(
              id: 'oi-${ci.id}',
              burgerId: ci.burgerId,
              burgerName: ci.burgerName,
              burgerImageUrl: ci.burgerImageUrl,
              quantity: ci.quantity,
              unitPrice: ci.burgerPrice,
              subtotal: ci.subtotal,
            ))
        .toList();
    return Order(
      id: id,
      orderNumber: orderNumber,
      status: OrderStatus.received,
      items: orderItems,
      totalAmount: total,
      taxAmount: tax,
      createdAt: _fixedCreatedAt,
      pickupAt: pickupAt != null ? DateTime.parse(pickupAt) : null,
    );
  }
}
