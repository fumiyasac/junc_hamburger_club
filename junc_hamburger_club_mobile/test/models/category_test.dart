import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/category.dart';

import '../helpers/fixtures.dart';

void main() {
  test('BurgerCategory.fromJson: /burgers/categories の各 item が解析できる', () {
    final json = loadFixture('categories.json');
    final list = (json['data'] as List).cast<Map<String, dynamic>>();

    expect(list, isNotEmpty);
    for (final item in list) {
      final cat = BurgerCategory.fromJson(item);
      expect(cat.id, isNotEmpty);
      expect(cat.name, isNotEmpty);
      expect(cat.emoji, isNotEmpty);
    }
  });
}
