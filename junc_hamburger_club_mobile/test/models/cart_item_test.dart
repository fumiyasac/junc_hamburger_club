import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/cart_item.dart';

import '../helpers/fixtures.dart';

void main() {
  test('CartItem.fromJson: /cart の各 item が解析できる', () {
    final data = loadFixtureData('cart.json');
    final items = (data['items'] as List).cast<Map<String, dynamic>>();

    expect(items, isNotEmpty, reason: 'fixture にカート item が入っている前提');
    for (final json in items) {
      final cart = CartItem.fromJson(json);
      expect(cart.id, isNotEmpty);
      expect(cart.burgerId, isNotEmpty);
      expect(cart.burgerName, isNotEmpty);
      expect(cart.quantity, greaterThan(0));
      // NOTE: 現行モデルは options snapshot (サーバが返す) を読んでいない。
      //       flutter-api-integration タスクで CartItem.options を追加する予定。
      //       詳細は docs/flutter_api_model_diffs.md
    }
  });
}
