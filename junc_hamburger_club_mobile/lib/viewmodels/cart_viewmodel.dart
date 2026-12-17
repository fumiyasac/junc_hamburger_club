import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/burger.dart';
import '../data/models/cart.dart';
import '../data/models/cart_item.dart';
import '../providers/providers.dart';

/// Cart 画面向け state。Cart エンベロープ (items + サーバー計算 totals) +
/// UI ステート (isLoading / error) をまとめて持つ。
///
/// **subtotal / tax / total は Cart から取り出した値をそのまま使う**。
/// 以前のように items から再計算しない (丸め・税率差・クーポン対応のため)。
class CartState {
  final Cart cart;
  final bool isLoading;
  final String? error;

  const CartState({
    this.cart = const Cart(),
    this.isLoading = false,
    this.error,
  });

  List<CartItem> get items => cart.items;
  double get subtotal => cart.subtotal;
  double get tax => cart.tax;
  double get total => cart.total;
  int get itemCount => cart.itemCount;
  bool get isEmpty => cart.isEmpty;

  CartState copyWith({
    Cart? cart,
    bool? isLoading,
    String? error,
    bool clearError = false,
  }) {
    return CartState(
      cart: cart ?? this.cart,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final cartViewModelProvider =
    NotifierProvider<CartViewModel, CartState>(CartViewModel.new);

class CartViewModel extends Notifier<CartState> {
  @override
  CartState build() => const CartState();

  Future<void> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final cart = await ref
          .read(cartRepositoryProvider)
          .addToCart(burger, quantity, optionIds: optionIds);
      state = state.copyWith(cart: cart, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }

  Future<void> updateQuantity(String cartItemId, int quantity) async {
    if (quantity <= 0) {
      await removeFromCart(cartItemId);
      return;
    }
    try {
      final cart = await ref
          .read(cartRepositoryProvider)
          .updateQuantity(cartItemId, quantity);
      state = state.copyWith(cart: cart);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> removeFromCart(String cartItemId) async {
    try {
      final cart =
          await ref.read(cartRepositoryProvider).removeFromCart(cartItemId);
      state = state.copyWith(cart: cart);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  Future<void> clearCart() async {
    try {
      final cart = await ref.read(cartRepositoryProvider).clearCart();
      state = state.copyWith(cart: cart);
    } catch (e) {
      state = state.copyWith(error: e.toString());
    }
  }

  bool containsBurger(String burgerId) {
    return state.items.any((i) => i.burgerId == burgerId);
  }

  int quantityFor(String burgerId) {
    try {
      return state.items.firstWhere((i) => i.burgerId == burgerId).quantity;
    } catch (_) {
      return 0;
    }
  }
}
