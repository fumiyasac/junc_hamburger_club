# Flutter Model ↔ API 契約 乖離一覧

このファイルは、Flutter の `junc_hamburger_club_mobile/lib/data/models/*.dart` が **現時点で user-api の実レスポンスから取りこぼしているフィールド** を記録する。実 API 配線 (`flutter-api-integration` Skill) で順次埋める対象。

- 契約の正本: `junc_hamburger_club_mobile/test/fixtures/api/*.json` (`scripts/record-fixtures.sh` 生成)
- model 側の対応: `junc_hamburger_club_mobile/lib/data/models/*.dart`

## 更新ルール

- フィールドを model 側に取り込んだら、該当行を本ファイルから削除
- API 側で新たにフィールドを追加したら、本ファイルに追記 (mobile-fixture-sync CI が fixture drift を検知するはず)

## 一覧 (2026-12-10 時点)

### `Burger` (burger_detail.json → `lib/data/models/burger.dart`)

現時点で乖離なし (2026-12-17 PR で `optionGroups` を model + 詳細画面 UI に取り込み済み)。

- `OptionGroup` / `OptionItem` を `lib/data/models/burger_option.dart` に新設
- 詳細画面 (`BurgerDetailScreen`) で必須/任意・単一/複数選択を自動判定して描画
- カート送信時のオプション受け渡しは **未対応** (CartRepository インターフェース変更が必要)。次 PR で対応予定

### `Order` (order_detail.json / orders_list.json → `lib/data/models/order.dart`)

現時点で乖離なし (2026-12-14 PR で解消済み):

- `pickupAt` / `updatedAt` を `Order` に `DateTime?` として追加
- `items[].optionCount` (slim) / `items[].options` (fat) を `OrderItem` に nullable フィールドとして追加
- `OrderItemOption` クラス新設 (`groupName` / `optionName` / `priceDelta`)

備考: `estimatedReadyAt` はモデル側にあり fixture にもある (一致)。

### `AppUser` (user_me.json → `lib/data/models/user.dart`)

現時点で乖離なし (2026-12-14 PR で `isActive` を model から撤去済み)。

### `Cart` / `CartItem` (cart.json → `lib/data/models/cart.dart`, `cart_item.dart`)

現時点で乖離なし (2026-12-18 PR で解消済み):

- 新規 `Cart` エンベロープ model (`lib/data/models/cart.dart`): `items / subtotal / tax / total`
- CartRepository (abstract + Mock + Api) の全操作を Cart 返しに統一
- CartViewModel.CartState: `cart` を保持し、`subtotal/tax/total` getter をサーバー値そのまま透過
- Mock 側はサーバー計算を模した合成 (税率 10% floor)。クーポン等が入っても上層は変更不要
- `items[].options` は #122 PR で対応済み

### `BurgerCategory`

現時点で乖離なし (fixture のキーと model フィールドが一致)。

## 対応方針の目安

- ~~Burger.optionGroups~~: 2026-12-17 PR で model + 詳細画面に取り込み済み
- ~~CartItem.options + CartRepository.addToCart(optionIds)~~: 2026-12-17 PR で対応済み
- ~~Cart エンベロープ (サーバー計算 subtotal/tax/total)~~: 2026-12-18 PR で対応済み

**docs/flutter_api_model_diffs.md の残タスクはすべて解消**。次の model 乖離が発生した際にここに追記する。
- ~~Order.pickupAt / updatedAt~~: 2026-12-14 PR で対応済み
- ~~AppUser.isActive~~: 2026-12-14 PR で撤去済み

対応する際は `.claude/skills/flutter-api-integration` と `.claude/skills/api-fixture-sync` を併読する。
