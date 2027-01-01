import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/data/models/cart.dart';
import 'package:junc_hamburger_club/data/models/cart_item.dart';
import 'package:junc_hamburger_club/data/models/category.dart';
import 'package:junc_hamburger_club/data/models/news.dart';
import 'package:junc_hamburger_club/data/models/order.dart';
import 'package:junc_hamburger_club/data/models/pickup_slot.dart';
import 'package:junc_hamburger_club/data/models/user.dart';
import 'package:junc_hamburger_club/data/repositories/burger_repository.dart';
import 'package:junc_hamburger_club/data/repositories/cart_repository.dart';
import 'package:junc_hamburger_club/data/repositories/news_repository.dart';
import 'package:junc_hamburger_club/data/repositories/order_repository.dart';
import 'package:junc_hamburger_club/data/repositories/pickup_slot_repository.dart';
import 'package:junc_hamburger_club/data/repositories/user_repository.dart';

import '../fixtures/auth_fixture.dart';
import '../fixtures/burger_fixture.dart';
import '../fixtures/cart_fixture.dart';
import '../fixtures/order_fixture.dart';

/// PoC で使う最小限の Fake Repository 群。
///
/// 設計方針:
/// - **本番 ViewModel / Notifier を `ProviderScope.overrides` で差し替えない**
///   (= Repository だけを差し替える)。検証対象の MVVM 配線は実装を通す。
/// - 各 Fake は自前の in-memory 状態を持ち、テスト間でシングルトン共有しない。
/// - 呼び出し回数を記録して、"注文が 1 回だけ登録される" ような重複登録検知を
///   テスト側で主張できるようにする。

// ─── User ─────────────────────────────────────────────────────────────────

class FakeUserRepository implements UserRepository {
  final AppUser _registeredUser;
  final String _validPassword;
  AppUser? _storedUser;

  int registerCalled = 0;
  int loginCalled = 0;

  FakeUserRepository({
    required AppUser registeredUser,
    required String validPassword,
  })  : _registeredUser = registeredUser,
        _validPassword = validPassword;

  @override
  Future<AuthResult> register(String name, String email, String password) async {
    registerCalled++;
    if (email == _registeredUser.email) {
      throw Exception('このメールアドレスは既に登録されています');
    }
    final user = AppUser(
      id: 'user-new',
      name: name,
      email: email,
      createdAt: DateTime.utc(2026, 1, 1),
    );
    return (user: user, token: AuthFixture.accessToken);
  }

  @override
  Future<AuthResult> login(String email, String password) async {
    loginCalled++;
    if (email == _registeredUser.email && password == _validPassword) {
      return (user: _registeredUser, token: AuthFixture.accessToken);
    }
    throw Exception('メールアドレスまたはパスワードが正しくありません');
  }

  @override
  Future<AppUser?> loadStoredUser() async => _storedUser;

  @override
  Future<void> saveUser(AppUser user, String token) async {
    _storedUser = user;
  }

  @override
  Future<void> clearUser() async {
    _storedUser = null;
  }

  @override
  Future<AppUser> updateProfile({required String name}) async {
    final updated = (_storedUser ?? _registeredUser).copyWith(name: name);
    _storedUser = updated;
    return updated;
  }

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

  @override
  Future<void> deleteAccount() async {
    _storedUser = null;
  }

  @override
  Future<String?> requestPasswordReset(String email) async => null;

  @override
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async {}
}

// ─── Burger ───────────────────────────────────────────────────────────────

class FakeBurgerRepository implements BurgerRepository {
  final List<Burger> _burgers;
  final List<BurgerCategory> _categories;

  FakeBurgerRepository({List<Burger>? burgers, List<BurgerCategory>? categories})
      : _burgers = burgers ?? BurgerFixture.all,
        _categories = categories ?? BurgerFixture.categories;

  @override
  Future<List<Burger>> getBurgers() async => List.unmodifiable(_burgers);

  @override
  Future<List<Burger>> getPopularBurgers() async =>
      _burgers.where((b) => b.isPopular).toList();

  @override
  Future<List<Burger>> getBurgersByCategory(String categoryId) async =>
      _burgers.where((b) => b.categoryId == categoryId).toList();

  @override
  Future<List<Burger>> searchBurgers(String query) async => _burgers
      .where((b) => b.name.toLowerCase().contains(query.toLowerCase()))
      .toList();

  @override
  Future<Burger?> getBurgerById(String id) async =>
      _burgers.where((b) => b.id == id).cast<Burger?>().firstWhere(
            (b) => b != null,
            orElse: () => null,
          );

  @override
  Future<List<BurgerCategory>> getCategories() async =>
      List.unmodifiable(_categories);
}

// ─── Cart ─────────────────────────────────────────────────────────────────

class FakeCartRepository implements CartRepository {
  Cart _cart;
  int _nextItemId;

  FakeCartRepository({Cart? initial})
      : _cart = initial ?? const Cart(),
        _nextItemId = (initial?.items.length ?? 0) + 1;

  @override
  Future<Cart> getCart() async => _cart;

  @override
  Future<Cart> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  }) async {
    // 選択された optionIds を burger.optionGroups から OptionItem snapshot に
    // 解決する。本番 API が返す CartItemOption shape に揃える
    // (`architecture_guideline.md` + `docs/options_rules.md` の #56 snapshot)。
    final resolvedOptions = <CartItemOption>[];
    if (optionIds != null && optionIds.isNotEmpty) {
      for (final group in burger.optionGroups) {
        for (final opt in group.options) {
          if (optionIds.contains(opt.id)) {
            resolvedOptions.add(CartItemOption(
              id: opt.id,
              groupName: group.name,
              name: opt.name,
              priceDelta: opt.priceDelta,
            ));
          }
        }
      }
    }

    final existingIdx =
        _cart.items.indexWhere((i) => i.burgerId == burger.id);
    final items = List<CartItem>.from(_cart.items);
    if (existingIdx >= 0) {
      final cur = items[existingIdx];
      items[existingIdx] = cur.copyWith(quantity: cur.quantity + quantity);
    } else {
      items.add(CartItem(
        id: 'ci-${_nextItemId++}',
        burgerId: burger.id,
        burgerName: burger.name,
        burgerPrice: burger.price,
        burgerImageUrl: burger.imageUrl,
        quantity: quantity,
        options: resolvedOptions,
      ));
    }
    _cart = CartFixture.computeTotals(items);
    return _cart;
  }

  @override
  Future<Cart> updateQuantity(String cartItemId, int quantity) async {
    final items = _cart.items
        .map((i) => i.id == cartItemId ? i.copyWith(quantity: quantity) : i)
        .toList();
    _cart = CartFixture.computeTotals(items);
    return _cart;
  }

  @override
  Future<Cart> removeFromCart(String cartItemId) async {
    final items = _cart.items.where((i) => i.id != cartItemId).toList();
    _cart = CartFixture.computeTotals(items);
    return _cart;
  }

  @override
  Future<Cart> clearCart() async {
    _cart = const Cart();
    return _cart;
  }
}

// ─── Order ────────────────────────────────────────────────────────────────

class FakeOrderRepository implements OrderRepository {
  final List<Order> _orders;
  int _nextId;

  int createOrderCalled = 0;

  FakeOrderRepository({List<Order>? initialHistory})
      : _orders = List<Order>.from(initialHistory ?? const <Order>[]),
        _nextId = (initialHistory?.length ?? 0) + 1;

  @override
  Future<Order> createOrder(
    List<CartItem> items, {
    String? notes,
    String? pickupAt,
  }) async {
    createOrderCalled++;
    final id = 'order-${_nextId++}';
    final order = OrderFixture.received(
      id: id,
      orderNumber: 'JC-${_nextId.toString().padLeft(4, '0')}',
      items: items,
      pickupAt: pickupAt,
    );
    _orders.add(order);
    return order;
  }

  @override
  Future<Order?> getOrderById(String id) async {
    for (final o in _orders) {
      if (o.id == id) return o;
    }
    return null;
  }

  @override
  Future<Order?> getCurrentOrder() async {
    for (final o in _orders.reversed) {
      if (o.status == OrderStatus.received ||
          o.status == OrderStatus.preparing ||
          o.status == OrderStatus.ready) {
        return o;
      }
    }
    return null;
  }

  @override
  Future<List<Order>> getOrderHistory() async =>
      List.unmodifiable(_orders.reversed);

  @override
  Future<Order> cancelOrder(String id) async {
    final idx = _orders.indexWhere((o) => o.id == id);
    if (idx < 0) throw Exception('ORDER_NOT_FOUND');
    final cancelled = _orders[idx].copyWith(status: OrderStatus.cancelled);
    _orders[idx] = cancelled;
    return cancelled;
  }
}

// ─── PickupSlot ──────────────────────────────────────────────────────────

class FakePickupSlotRepository implements PickupSlotRepository {
  final PickupSlotDay _day;

  FakePickupSlotRepository({PickupSlotDay? day})
      : _day = day ??
            const PickupSlotDay(
              date: '2026-01-01',
              slots: [],
            );

  @override
  Future<PickupSlotDay> getSlots() async => _day;
}

// ─── News ────────────────────────────────────────────────────────────────

class FakeNewsRepository implements NewsRepository {
  @override
  Future<List<News>> getLatestNews({int limit = 3}) async => const [];

  @override
  Future<NewsDetail?> getNewsById(String id) async => null;
}
