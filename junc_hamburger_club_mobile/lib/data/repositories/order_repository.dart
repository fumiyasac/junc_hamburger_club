import '../models/cart_item.dart';
import '../models/order.dart';

abstract class OrderRepository {
  /// 注文を確定する。
  /// `pickupAt` は /pickup-slots で選択したスロットの開始時刻 (JST, ISO8601)。
  /// null なら「店舗に任せる」扱いでサーバーが規定値を割り当てる。
  Future<Order> createOrder(
    List<CartItem> items, {
    String? notes,
    String? pickupAt,
  });

  Future<Order?> getOrderById(String id);
  Future<Order?> getCurrentOrder();
  Future<List<Order>> getOrderHistory();
}
