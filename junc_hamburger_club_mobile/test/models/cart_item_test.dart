import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/cart_item.dart';

import '../helpers/fixtures.dart';

void main() {
  group('CartItem.fromJson', () {
    test('/cart の各 item が解析できる', () {
      final data = loadFixtureData('cart.json');
      final items = (data['items'] as List).cast<Map<String, dynamic>>();

      expect(items, isNotEmpty, reason: 'fixture にカート item が入っている前提');
      for (final json in items) {
        final cart = CartItem.fromJson(json);
        expect(cart.id, isNotEmpty);
        expect(cart.burgerId, isNotEmpty);
        expect(cart.burgerName, isNotEmpty);
        expect(cart.quantity, greaterThan(0));
      }
    });

    test('options スナップショットを CartItemOption のリストとして読む', () {
      final data = loadFixtureData('cart.json');
      final items = (data['items'] as List).cast<Map<String, dynamic>>();
      // fixture 側で options を持つ item が 1 件以上あることを前提とする
      final withOptions = items.firstWhere(
        (j) => (j['options'] as List?)?.isNotEmpty ?? false,
        orElse: () => throw StateError('fixture に options を含む item が無い'),
      );

      final cart = CartItem.fromJson(withOptions);
      expect(cart.options, isNotEmpty);
      final first = cart.options.first;
      expect(first.id, isNotEmpty);
      expect(first.groupName, isNotEmpty);
      expect(first.name, isNotEmpty);
    });

    test('options が無い場合は空リスト (default) として読める', () {
      final cart = CartItem.fromJson({
        'id': '1',
        'burgerId': '2',
        'burgerName': 'test',
        'burgerPrice': 500,
        'burgerImageUrl': null,
        'quantity': 1,
      });
      expect(cart.options, isEmpty);
      expect(cart.optionsDelta, 0);
      expect(cart.subtotal, 500);
    });

    test('subtotal は (burgerPrice + optionsDelta) × quantity', () {
      const cart = CartItem(
        id: '1',
        burgerId: '2',
        burgerName: 'test',
        burgerPrice: 1000,
        quantity: 2,
        options: [
          CartItemOption(
            id: 'o1',
            groupName: 'パティ',
            name: 'ダブル',
            priceDelta: 600,
          ),
        ],
      );
      expect(cart.optionsDelta, 600);
      expect(cart.subtotal, (1000 + 600) * 2);
    });
  });
}
