import '../models/burger.dart';
import '../models/cart_item.dart';

abstract class CartRepository {
  Future<List<CartItem>> getCartItems();
  Future<CartItem> addToCart(Burger burger, int quantity);
  Future<CartItem> updateQuantity(String cartItemId, int quantity);
  Future<void> removeFromCart(String cartItemId);
  Future<void> clearCart();
}
