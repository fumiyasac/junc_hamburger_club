// Burger.optionGroups の parse を burger_detail.json で検証する。

import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';

import '../helpers/fixtures.dart';

void main() {
  group('Burger.optionGroups (/burgers/:id)', () {
    test('詳細 fixture から OptionGroup のリストが取れる', () {
      final data = loadFixtureData('burger_detail.json');
      final burger = Burger.fromJson(data);

      expect(burger.optionGroups, isNotEmpty);

      // 「パティ」グループ: 必須 / 単一選択 / 2 項目 (シングル / ダブル)
      final patty = burger.optionGroups.firstWhere((g) => g.name == 'パティ');
      expect(patty.isRequired, isTrue);
      expect(patty.isSingleSelect, isTrue);
      expect(patty.minSelect, 1);
      expect(patty.maxSelect, 1);
      expect(patty.options.length, 2);
      final double = patty.options.firstWhere((o) => o.name == 'ダブル');
      expect(double.priceDelta, 600);
    });

    test('isAvailable=false のオプションを読める (アボカド売切)', () {
      final data = loadFixtureData('burger_detail.json');
      final burger = Burger.fromJson(data);

      final topping =
          burger.optionGroups.firstWhere((g) => g.name == '追加トッピング');
      expect(topping.isRequired, isFalse);
      expect(topping.maxSelect, 3);

      final avocado = topping.options.firstWhere((o) => o.name == 'アボカド');
      expect(avocado.isAvailable, isFalse);
    });

    test('一覧 /burgers のレスポンスでは optionGroups が空リストとして読める', () {
      final data = loadFixtureData('burgers_list.json');
      final first = (data['burgers'] as List).first as Map<String, dynamic>;
      final burger = Burger.fromJson(first);
      expect(burger.optionGroups, isEmpty);
    });
  });
}
