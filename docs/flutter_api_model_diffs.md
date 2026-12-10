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

| フィールド | fixture にある | model にある | 備考 |
|---|---|---|---|
| `pickupAt` | ✅ | ❌ | 受け取り予定時刻 (#54 pickup_slot_counters 由来)。注文確定時に送信、一覧/詳細で表示する想定 |
| `updatedAt` | ✅ | ❌ | 最終更新時刻。注文ステータス変化の鮮度表示や SWR リフレッシュ判定に使える |

備考: `estimatedReadyAt` はモデル側にあり fixture にもある (一致)。

### `AppUser` (user_me.json → `lib/data/models/user.dart`)

| フィールド | fixture にある | model にある | 備考 |
|---|---|---|---|
| `isActive` | ❌ | ✅ (default: true) | `/users/me` のレスポンスに `isActive` は含まれない (そもそもログイン中なら true)。Model から削除するか、デフォルト値のまま放置するか要判断 |

### `BurgerCategory`, `CartItem`

現時点で乖離なし (fixture のキーと model フィールドが一致)。

## 対応方針の目安

- Burger.optionGroups: **実装タスクが大きい** (`OptionGroup` / `OptionItem` 新設 + 詳細画面 UI + カート連携) → 独立 PR で対応
- Order.pickupAt / updatedAt: **実装が軽い** (`DateTime?` フィールド追加 + fromJson) → 他の Order 変更のついでで良い
- AppUser.isActive: **撤去を推奨** (API に無いフィールドを model に持ち続けると混乱の元)

対応する際は `.claude/skills/flutter-api-integration` と `.claude/skills/api-fixture-sync` を併読する。
