import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/burger.dart';
import '../data/models/cart.dart';
import '../data/models/cart_item.dart';
import '../providers/providers.dart';
import 'auth_viewmodel.dart';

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
  CartState build() {
    // ログイン済みなら起動時に 1 回 `GET /cart` を叩き、前セッションで
    // サーバに残っている items を復元する。未ログインのときは何もしない
    // (401 → Interceptor が signout を飛ばして login 画面に戻る無駄を避ける)。
    final isLoggedIn = ref.read(authViewModelProvider).isLoggedIn;
    if (isLoggedIn) {
      Future.microtask(loadCart);
    }
    // ログイン状態の遷移 (false → true) を監視して loadCart を再実行。
    // Notifier.build() は再呼ばれないので listen で補う。
    ref.listen<bool>(
      authViewModelProvider.select((s) => s.isLoggedIn),
      (prev, next) {
        if (next && prev != true) {
          loadCart();
        } else if (!next && prev == true) {
          // サインアウト時はローカル state を空に戻す (サーバ側の cart は維持)
          state = const CartState();
        }
      },
    );
    return const CartState();
  }

  /// `GET /cart` を叩いて現在のカート内容で state を上書きする。
  /// 失敗時は silently フォールバック (空 cart のまま、他の画面を壊さない)。
  Future<void> loadCart() async {
    try {
      final cart = await ref.read(cartRepositoryProvider).getCart();
      state = state.copyWith(cart: cart, clearError: true);
    } catch (_) {
      // 401 系は Interceptor が処理するので、ここでは state.error に積まない
      // (カート画面を開く前に赤バナーが出る等、過剰な通知を避けるため)
    }
  }

  /// 成功 true / 失敗 false を返す。呼び出し側の SnackBar 分岐用。
  Future<bool> addToCart(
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
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return false;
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
