import '../models/burger.dart';
import '../models/cart_item.dart';
import 'cart_repository.dart';

class MockCartRepository implements CartRepository {
  final List<CartItem> _items = [];

  @override
  Future<List<CartItem>> getCartItems() async {
    return List.unmodifiable(_items);
  }

  @override
  Future<CartItem> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  }) async {
    // optionIds から CartItemOption のスナップショットを合成する
    // (Burger.optionGroups が空のときは空リスト)
    final snapshot = _snapshotOptions(burger, optionIds);
    final optionKey = _optionsKey(snapshot);

    // 同じ burgerId + 同じ optionKey ならマージ (数量加算)
    final existingIdx = _items.indexWhere(
      (i) => i.burgerId == burger.id && _optionsKey(i.options) == optionKey,
    );
    if (existingIdx != -1) {
      final existing = _items[existingIdx];
      final updated = existing.copyWith(quantity: existing.quantity + quantity);
      _items[existingIdx] = updated;
      return updated;
    }

    final item = CartItem(
      id: 'cart_${burger.id}_${DateTime.now().millisecondsSinceEpoch}',
      burgerId: burger.id,
      burgerName: burger.name,
      burgerPrice: burger.price,
      burgerImageUrl: burger.imageUrl,
      quantity: quantity,
      options: snapshot,
    );
    _items.add(item);
    return item;
  }

  @override
  Future<CartItem> updateQuantity(String cartItemId, int quantity) async {
    final index = _items.indexWhere((i) => i.id == cartItemId);
    if (index == -1) throw Exception('Cart item not found');
    final updated = _items[index].copyWith(quantity: quantity);
    _items[index] = updated;
    return updated;
  }

  @override
  Future<void> removeFromCart(String cartItemId) async {
    _items.removeWhere((i) => i.id == cartItemId);
  }

  @override
  Future<void> clearCart() async {
    _items.clear();
  }

  List<CartItemOption> _snapshotOptions(Burger burger, List<String>? ids) {
    if (ids == null || ids.isEmpty) return const [];
    final snapshot = <CartItemOption>[];
    for (final group in burger.optionGroups) {
      for (final opt in group.options) {
        if (ids.contains(opt.id)) {
          snapshot.add(CartItemOption(
            id: opt.id,
            groupName: group.name,
            name: opt.name,
            priceDelta: opt.priceDelta,
          ));
        }
      }
    }
    return snapshot;
  }

  /// マージ判定用のキー。option.id をソートして結合。
  String _optionsKey(List<CartItemOption> options) {
    final ids = options.map((o) => o.id).toList()..sort();
    return ids.join(',');
  }
}
