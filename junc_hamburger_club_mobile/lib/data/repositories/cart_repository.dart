import '../models/burger.dart';
import '../models/cart_item.dart';

abstract class CartRepository {
  Future<List<CartItem>> getCartItems();

  /// `optionIds` はバーガー詳細画面で選んだ `OptionItem.id` のリスト。
  /// `null` または空のときはオプションなしでカート追加する。
  Future<CartItem> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  });

  Future<CartItem> updateQuantity(String cartItemId, int quantity);
  Future<void> removeFromCart(String cartItemId);
  Future<void> clearCart();
}
