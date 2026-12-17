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

### `Cart` / `CartItem` (cart.json → `lib/data/models/cart_item.dart`)

| フィールド | fixture にある | model にある | 備考 |
|---|---|---|---|
| ルート `subtotal` / `tax` / `total` | ✅ | ❌ | API がサーバー計算で返す金額。Flutter 側は `CartState` の getter で `(burgerPrice + optionsDelta) * quantity` から再計算しており、サーバー値を信用していない。将来クーポン適用や丸め差分を考えると `Cart` エンベロープ model を新設してサーバー値を正とするのが望ましい |
| ~~`items[].options`~~ | ✅ | ✅ | 2026-12-17 PR で `CartItemOption` を新設し `CartItem.options` として取り込み済み。`subtotal` は optionsDelta を含めて計算される。カート送信時は `addToCart(optionIds: [...])` で payload 化 |
| `items[].unitPrice` / `items[].subtotal` | ✅ | ❌ | API 側で計算済み。現状は未使用 (`burgerPrice + optionsDelta` で代用) |

### `BurgerCategory`

現時点で乖離なし (fixture のキーと model フィールドが一致)。

## 対応方針の目安

- ~~Burger.optionGroups~~: 2026-12-17 PR で model + 詳細画面に取り込み済み
- ~~CartItem.options + CartRepository.addToCart(optionIds)~~: 2026-12-17 PR で対応済み
- Cart エンベロープ (ルート subtotal/tax/total) をサーバー値に切り替え: **要検討** (クライアント側計算からサーバー側計算への切替 + クーポン導入時の UI 変更) → 独立 PR
- ~~Order.pickupAt / updatedAt~~: 2026-12-14 PR で対応済み
- ~~AppUser.isActive~~: 2026-12-14 PR で撤去済み

対応する際は `.claude/skills/flutter-api-integration` と `.claude/skills/api-fixture-sync` を併読する。
