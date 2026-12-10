// モデルが実 API レスポンス (フィクスチャ) をそのまま受け付けられることを検証する。
// バックエンドのフィールド名が変わると scripts/record-fixtures.sh で差分が出て、
// それを取り込んだ段階で fromJson が落ちる → CI で検知できる仕組み。

import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';

import '../helpers/fixtures.dart';

void main() {
  group('Burger.fromJson', () {
    test('一覧 /burgers の先頭 item が解析できる', () {
      final data = loadFixtureData('burgers_list.json');
      final first = (data['burgers'] as List).first as Map<String, dynamic>;

      final burger = Burger.fromJson(first);

      expect(burger.id, isNotEmpty);
      expect(burger.name, isNotEmpty);
      expect(burger.price, greaterThan(0));
      expect(burger.description, isNotEmpty);
      // rating / reviewCount は 0 以上
      expect(burger.rating, greaterThanOrEqualTo(0));
      expect(burger.reviewCount, greaterThanOrEqualTo(0));
    });

    test('詳細 /burgers/:id (optionGroups 付き) も余計なキーで落ちない', () {
      // 現状の Burger.fromJson は optionGroups を読まないが、未知キーは無視される設計。
      // 実 API 配線タスクで optionGroups の model を追加する際も、既存テストは壊れないこと。
      final data = loadFixtureData('burger_detail.json');

      final burger = Burger.fromJson(data);

      expect(burger.id, isNotEmpty);
      expect(burger.name, isNotEmpty);
    });
  });
}
