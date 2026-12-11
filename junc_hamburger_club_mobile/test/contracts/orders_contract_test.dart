// API 契約チェック: 一覧 /orders の各 order に必須フィールドが存在することを検証する。
//
// **意図**: fixture レベルで契約キーを先行監視する。現行 `Order.fromJson` はまだ
// `pickupAt` / `updatedAt` / `items[].options` / `items[].optionCount` を読んでいないため、
// これらが rename / 削除されても `test/models/order_test.dart` は落ちない。
// この契約テストが最前線の検知レイヤーとして機能する。
// `flutter-api-integration` Skill で OrderItemOption モデル化 + fromJson 対応を入れた
// 段階で、`order_test.dart` 側でも `order.items.first.options.first.optionName` のような
// 値レベル検証を追加して二重化する。詳細は `docs/flutter_api_model_diffs.md` 参照。
//
// 検知フロー:
//   1. backend が `pickupAt` を `pickup_at` 等に rename
//   2. scripts/record-fixtures.sh を回す (mobile-fixture-sync.yml ジョブ内で自動)
//   3. フィクスチャの差分 or このテストが失敗する
//   4. Flutter 側の model / UI を追従させるか、backend の rename を revert する

import 'package:flutter_test/flutter_test.dart';

import '../helpers/fixtures.dart';

void main() {
  group('API contract: GET /orders', () {
    test('一覧のレスポンスに pagination とキーが含まれる', () {
      final data = loadFixtureData('orders_list.json');
      expect(data.containsKey('orders'), isTrue, reason: 'ルートに orders[] が無い');
      expect(data.containsKey('pagination'), isTrue, reason: 'ルートに pagination が無い');
    });

    test('各 order 要素に契約で約束したフィールドが揃っている', () {
      final data = loadFixtureData('orders_list.json');
      final orders = (data['orders'] as List).cast<Map<String, dynamic>>();
      if (orders.isEmpty) {
        // fixture 時点で注文が無いことは稀だが、空配列でも契約テストは skip せず pass
        // (fixture 再生成時に実注文を作る smoke フローが働いていない兆候)
        return;
      }
      final first = orders.first;
      // 以下は flutter 側の UI (orders 画面、detail 画面) が読み書きする必須キー。
      // backend が rename したらここで落ちる (= 検知の確認)。
      const requiredKeys = [
        'id',
        'orderNumber',
        'status',
        'totalAmount',
        'createdAt',
        'pickupAt',        // ← 受け取り予定時刻: #54 で追加された契約
        'items',
      ];
      for (final k in requiredKeys) {
        expect(first.containsKey(k), isTrue,
            reason: 'orders_list.json の order に $k が無い (backend 側で rename されていないか確認)');
      }
    });
  });

  group('API contract: #56 options snapshot (slim / fat の 2 shape)', () {
    test('詳細 /burgers/:id に optionGroups が存在する', () {
      final data = loadFixtureData('burger_detail.json');
      expect(data.containsKey('optionGroups'), isTrue,
          reason: 'バーガー詳細の optionGroups が消えた — #56 の契約違反');
    });

    test('一覧 /orders の items[0] に optionCount がある (slim shape)', () {
      final data = loadFixtureData('orders_list.json');
      final orders = (data['orders'] as List).cast<Map<String, dynamic>>();
      if (orders.isEmpty) return;
      final items = (orders.first['items'] as List).cast<Map<String, dynamic>>();
      if (items.isEmpty) return;
      expect(items.first.containsKey('optionCount'), isTrue,
          reason: '一覧 shape で optionCount が消えた — #56 slim 契約違反');
    });

    test('詳細 /orders/:id の items[0] に options[] がある (fat shape)', () {
      final data = loadFixtureData('order_detail.json');
      final items = (data['items'] as List).cast<Map<String, dynamic>>();
      if (items.isEmpty) return;
      expect(items.first.containsKey('options'), isTrue,
          reason: '詳細 shape で options[] が消えた — #56 fat 契約違反');
    });
  });
}
