import '../models/cart_item.dart';
import '../models/order.dart';

abstract class OrderRepository {
  Future<Order> createOrder(List<CartItem> items, {String? notes});
  Future<Order?> getOrderById(String id);
  Future<Order?> getCurrentOrder();
  Future<List<Order>> getOrderHistory();
}
