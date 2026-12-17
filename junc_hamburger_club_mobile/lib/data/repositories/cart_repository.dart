import '../models/burger.dart';
import '../models/cart.dart';

/// Cart 操作系はすべて **Cart エンベロープ** (items + サーバー計算 totals)
/// を返す。クライアント側で subtotal/tax/total を計算しない。
abstract class CartRepository {
  Future<Cart> getCart();

  /// `optionIds` はバーガー詳細画面で選んだ `OptionItem.id` のリスト。
  /// `null` または空のときはオプションなしでカート追加する。
  Future<Cart> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  });

  Future<Cart> updateQuantity(String cartItemId, int quantity);
  Future<Cart> removeFromCart(String cartItemId);
  Future<Cart> clearCart();
}
