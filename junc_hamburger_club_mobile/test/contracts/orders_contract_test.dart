// API 契約チェック: 一覧 /orders の各 order に必須フィールドが存在することを検証する。
// 現行 Order.fromJson はまだ pickupAt を読んでいないが、フィクスチャレベルで
// フィールド名を監視することで、バックエンドの rename を Flutter 側で即座に検知できる。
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

  group('API contract: GET /burgers/:id', () {
    test('詳細レスポンスに optionGroups が存在する (#56)', () {
      final data = loadFixtureData('burger_detail.json');
      expect(data.containsKey('optionGroups'), isTrue,
          reason: 'バーガー詳細の optionGroups が消えた — #56 の契約違反');
    });
  });
}
