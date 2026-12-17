import '../models/burger.dart';
import '../models/cart.dart';
import '../models/cart_item.dart';
import 'cart_repository.dart';

class MockCartRepository implements CartRepository {
  static const _taxRate = 0.1;

  final List<CartItem> _items = [];

  @override
  Future<Cart> getCart() async => _buildCart();

  @override
  Future<Cart> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  }) async {
    final snapshot = _snapshotOptions(burger, optionIds);
    final optionKey = _optionsKey(snapshot);

    // 同じ burgerId + 同じ optionKey ならマージ (数量加算)、
    // 違えば別アイテムとして並ぶ (詳細は #122 参照)
    final existingIdx = _items.indexWhere(
      (i) => i.burgerId == burger.id && _optionsKey(i.options) == optionKey,
    );
    if (existingIdx != -1) {
      final existing = _items[existingIdx];
      _items[existingIdx] =
          existing.copyWith(quantity: existing.quantity + quantity);
    } else {
      _items.add(CartItem(
        id: 'cart_${burger.id}_${DateTime.now().millisecondsSinceEpoch}',
        burgerId: burger.id,
        burgerName: burger.name,
        burgerPrice: burger.price,
        burgerImageUrl: burger.imageUrl,
        quantity: quantity,
        options: snapshot,
      ));
    }
    return _buildCart();
  }

  @override
  Future<Cart> updateQuantity(String cartItemId, int quantity) async {
    final index = _items.indexWhere((i) => i.id == cartItemId);
    if (index == -1) throw Exception('Cart item not found');
    _items[index] = _items[index].copyWith(quantity: quantity);
    return _buildCart();
  }

  @override
  Future<Cart> removeFromCart(String cartItemId) async {
    _items.removeWhere((i) => i.id == cartItemId);
    return _buildCart();
  }

  @override
  Future<Cart> clearCart() async {
    _items.clear();
    return _buildCart();
  }

  /// サーバー計算を模したビルダー:
  ///   subtotal = Σ item.subtotal (burgerPrice + optionsDelta) × quantity
  ///   tax      = subtotal × 10% を整数に切り捨て
  ///   total    = subtotal + tax
  Cart _buildCart() {
    final subtotal = _items.fold<double>(0, (sum, i) => sum + i.subtotal);
    final tax = (subtotal * _taxRate).floorToDouble();
    final total = subtotal + tax;
    return Cart(
      items: List.unmodifiable(_items),
      subtotal: subtotal,
      tax: tax,
      total: total,
    );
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

  String _optionsKey(List<CartItemOption> options) {
    final ids = options.map((o) => o.id).toList()..sort();
    return ids.join(',');
  }
}
