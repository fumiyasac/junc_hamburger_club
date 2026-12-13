# Flutter Model ↔ API 契約 乖離一覧

このファイルは、Flutter の `junc_hamburger_club_mobile/lib/data/models/*.dart` が **現時点で user-api の実レスポンスから取りこぼしているフィールド** を記録する。実 API 配線 (`flutter-api-integration` Skill) で順次埋める対象。

- 契約の正本: `junc_hamburger_club_mobile/test/fixtures/api/*.json` (`scripts/record-fixtures.sh` 生成)
- model 側の対応: `junc_hamburger_club_mobile/lib/data/models/*.dart`

## 更新ルール

- フィールドを model 側に取り込んだら、該当行を本ファイルから削除
- API 側で新たにフィールドを追加したら、本ファイルに追記 (mobile-fixture-sync CI が fixture drift を検知するはず)

## 一覧 (2026-12-10 時点)

### `Burger` (burger_detail.json → `lib/data/models/burger.dart`)

| フィールド | fixture にある | model にある | 備考 |
|---|---|---|---|
| `optionGroups` | ✅ | ❌ | #56 で追加された options snapshot。詳細画面 (`BurgerDetailScreen`) で表示する想定。`List<OptionGroup>` + `OptionItem` 型を新設する必要あり |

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
| ルート `subtotal` / `tax` / `total` | ✅ | ❌ | API がサーバー計算で返す金額。Flutter 側は `CartState` の getter で `burgerPrice * quantity` から再計算しており、サーバー値を信用していない。将来クーポン適用や丸め差分を考えると `Cart` エンベロープ model を新設してサーバー値を正とするのが望ましい |
| `items[].options` | ✅ | ❌ | #56 options snapshot のカート側コピー。カート画面でオプション表示するなら必須 |
| `items[].unitPrice` / `items[].subtotal` | ✅ | ❌ | API 側で計算済み。現状は未使用 (`burgerPrice * quantity` で代用) |

### `BurgerCategory`

現時点で乖離なし (fixture のキーと model フィールドが一致)。

## 対応方針の目安

- Burger.optionGroups: **実装タスクが大きい** (`OptionGroup` / `OptionItem` 新設 + 詳細画面 UI + カート連携) → 独立 PR で対応
- Cart エンベロープ + CartItem.options: **要検討** (クライアント側計算からサーバー側計算への切替 + UI 変更) → 独立 PR
- ~~Order.pickupAt / updatedAt~~: 2026-12-14 PR で対応済み
- ~~AppUser.isActive~~: 2026-12-14 PR で撤去済み

対応する際は `.claude/skills/flutter-api-integration` と `.claude/skills/api-fixture-sync` を併読する。
