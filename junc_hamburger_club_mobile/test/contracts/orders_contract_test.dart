// API 契約チェック: 一覧 /orders の各 order に必須フィールドが存在することを検証する。
//
// **意図**: fixture レベルで契約キーを先行監視する二段構えの外側。`test/models/order_test.dart`
// が値レベルで `pickupAt` / `updatedAt` / `items[].options` / `items[].optionCount` を
// assert しているので、backend が rename したら model テストも落ちる。本契約テストは
// それより軽量で、キー存在だけを確認して failure の局在を早めるために残す。
// Burger.optionGroups はまだ model 未対応なので、本テストが唯一の検知手段 (見た目通り)。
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

    test('optionGroups の各要素と options に必須キーが揃っている', () {
      final data = loadFixtureData('burger_detail.json');
      final groups =
          (data['optionGroups'] as List).cast<Map<String, dynamic>>();
      if (groups.isEmpty) return; // 空でも契約テストは skip せず pass
      // group レベル必須キー
      const groupKeys = [
        'id',
        'name',
        'isRequired',
        'minSelect',
        'maxSelect',
        'options',
      ];
      for (final k in groupKeys) {
        expect(groups.first.containsKey(k), isTrue,
            reason: 'optionGroups[0] に $k が無い (backend 側 rename 疑い)');
      }
      final options =
          (groups.first['options'] as List).cast<Map<String, dynamic>>();
      if (options.isEmpty) return;
      // option レベル必須キー (UI が priceDelta / isAvailable を直接参照)
      const optionKeys = ['id', 'name', 'priceDelta', 'isAvailable'];
      for (final k in optionKeys) {
        expect(options.first.containsKey(k), isTrue,
            reason:
                'optionGroups[0].options[0] に $k が無い (UI の金額反映 / 売切表示に影響)');
      }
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
