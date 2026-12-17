// MockCartRepository が optionIds から CartItemOption を合成し、
// 同じオプション組み合わせはマージ、違う組み合わせは別アイテムとして
// 保持することを検証する。Cart エンベロープの subtotal/tax/total も確認。

import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/data/models/burger_option.dart';
import 'package:junc_hamburger_club/data/repositories/cart_mock_repository.dart';

const _patty = OptionGroup(
  id: 'g1',
  name: 'パティ',
  isRequired: true,
  minSelect: 1,
  maxSelect: 1,
  options: [
    OptionItem(id: 'p1', name: 'シングル', priceDelta: 0),
    OptionItem(id: 'p2', name: 'ダブル', priceDelta: 600),
  ],
);

const _topping = OptionGroup(
  id: 'g2',
  name: '追加トッピング',
  maxSelect: 3,
  options: [
    OptionItem(id: 't1', name: 'チェダー', priceDelta: 150),
    OptionItem(id: 't2', name: 'ベーコン', priceDelta: 200),
  ],
);

const _burger = Burger(
  id: 'b1',
  categoryId: 'c1',
  name: 'JUNC クラシック',
  description: '',
  price: 980,
  optionGroups: [_patty, _topping],
);

void main() {
  test('addToCart(optionIds=[p2, t1]) → CartItemOption が合成される', () async {
    final repo = MockCartRepository();

    final cart = await repo.addToCart(_burger, 1, optionIds: ['p2', 't1']);
    final item = cart.items.single;

    expect(item.options.length, 2);
    expect(item.options.map((o) => o.name), containsAll(['ダブル', 'チェダー']));
    expect(item.optionsDelta, 600 + 150);
    expect(item.subtotal, (980 + 750) * 1);
  });

  test('同じオプション組み合わせで再追加 → マージされて quantity 加算', () async {
    final repo = MockCartRepository();
    await repo.addToCart(_burger, 1, optionIds: ['p1']);
    final cart = await repo.addToCart(_burger, 2, optionIds: ['p1']);

    expect(cart.items.length, 1);
    expect(cart.items.first.quantity, 3);
  });

  test('異なるオプション組み合わせは別アイテムとして並ぶ', () async {
    final repo = MockCartRepository();
    await repo.addToCart(_burger, 1, optionIds: ['p1']);
    final cart = await repo.addToCart(_burger, 1, optionIds: ['p2', 't1']);

    expect(cart.items.length, 2);
    expect(cart.items[0].optionsDelta, 0);
    expect(cart.items[1].optionsDelta, 750);
  });

  test('optionIds=null → オプションなしで追加', () async {
    final repo = MockCartRepository();
    final cart = await repo.addToCart(_burger, 1);
    final item = cart.items.single;

    expect(item.options, isEmpty);
    expect(item.optionsDelta, 0);
    expect(item.subtotal, 980);
  });

  test('Cart エンベロープ: subtotal/tax/total がサーバー計算ルールで合成される', () async {
    final repo = MockCartRepository();
    // 980 + 600 (ダブル) = 1580 → subtotal, tax = 158 (10% floor), total = 1738
    final cart = await repo.addToCart(_burger, 1, optionIds: ['p2']);

    expect(cart.subtotal, 1580);
    expect(cart.tax, 158);
    expect(cart.total, 1738);
    expect(cart.itemCount, 1);
  });
}
