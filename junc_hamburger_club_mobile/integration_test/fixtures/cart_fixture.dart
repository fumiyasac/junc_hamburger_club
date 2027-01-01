import 'package:junc_hamburger_club/data/models/cart.dart';
import 'package:junc_hamburger_club/data/models/cart_item.dart';

import 'burger_fixture.dart';

/// Cart の初期状態を組み立てるヘルパー。サーバー計算値 (subtotal/tax/total) を
/// クライアント側で再現する関係上、ここで税率 10% を明示している。
///
/// 実コードの `CartRepository` 実装は税率をサーバー計算値として扱う方針なので、
/// ここは **テスト用 Fake の初期状態** 専用。本番側の税率変更が入った場合は
/// この fixture も揃えること。
abstract final class CartFixture {
  CartFixture._();

  /// 税率 10% (サーバー計算と揃える) — テスト用 Fake で Cart を合成する時だけ使う。
  static const double _taxRate = 0.10;

  static Cart empty() => const Cart();

  /// 指定バーガーが 1 件入った状態 (数量は引数、既定 1)。
  static Cart withBurger({
    required String cartItemId,
    int quantity = 1,
  }) {
    final burger = BurgerFixture.classic;
    final item = CartItem(
      id: cartItemId,
      burgerId: burger.id,
      burgerName: burger.name,
      burgerPrice: burger.price,
      burgerImageUrl: burger.imageUrl,
      quantity: quantity,
    );
    return computeTotals([item]);
  }

  /// items から subtotal / tax / total を計算して Cart を組み立てる。
  /// CartRepository Fake がカート更新を返す時に使う。
  static Cart computeTotals(List<CartItem> items) {
    final subtotal = items.fold<double>(0, (sum, i) => sum + i.subtotal);
    final tax = subtotal * _taxRate;
    final total = subtotal + tax;
    return Cart(items: items, subtotal: subtotal, tax: tax, total: total);
  }
}
