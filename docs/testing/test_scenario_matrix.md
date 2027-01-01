# test_scenario_matrix.md — Phase 1 シナリオ対応表

Maestro の 15 active + 1 _disabled flow を、Unit / Widget / integration_test / Maestro の 4 レイヤーに再配置する。
初期方針は task doc §7 の推奨に従うが、実コード (`lib/presentation/**`, `test/**`) と既存 Unit/Widget の重複を避けるため一部調整した。

## 1. 変更の判断基準

- **検証したい挙動が Flutter の Widget / ViewModel で閉じるか**: 閉じるなら integration_test か Widget Test。
- **プラットフォーム (キーボード, Semantics tree, 遷移) を含めた Black-box 保証が必要か**: 必要なら Maestro。
- **既存 Unit/Widget テストで同等の検証がされているか**: されているなら重複実装しない (任意で言及のみ)。
- **動的 Semantics identifier に依存するか**: 依存するなら Maestro では flaky なので integration_test へ寄せる。

## 2. トレーサビリティマトリクス

| Scenario ID | 既存 Flow | 検証目的 | 前提条件 | 移行先 | 新規テストファイル | Assertion (抜粋) | 移行状況 |
|---|---|---|---|---|---|---|---|
| IT-001 | existing_user_login | 既登録ユーザーが login モードでログイン → /home 遷移 | `registeredUser` fixture | integration_test (PoC) | `integration_test/smoke_test.dart` | `isLoggedIn == true`, `router.location == '/home'`, エラー表示なし | ✅ 実装済 |
| IT-002 | cart_quantity_and_clear | カート数量 +/-, `すべて削除` で空に戻る | `authenticated` + `cartWithItems(1 item ×1)` | integration_test (PoC) | `integration_test/smoke_test.dart` | 数量表示 1→2→1 (`verifyItemQuantity`, innermost qty Row に scope)、合計 ¥1078→¥2156→¥1078 (`verifyTotalPrice`)、`すべて削除` で空表示 (`verifyEmpty`)、空時は `_EmptyCart` widget が body を置換するため submit ボタン自体が非表示 (`verifySubmitAbsent`) | ✅ 実装済 |
| IT-003 | happy_path (後半) | 商品選択 → カート追加 → 注文確定 → 注文完了画面 | `authenticated` + `emptyCart` + `burger` fixture | integration_test (PoC) | `integration_test/smoke_test.dart` | 注文登録が **1 回** だけ (`createOrderCalled == 1`) 、`orderNumber` 表示、注文後は Fake cart が空 (`env.cartRepository.getCart().isEmpty == true` — `_placeOrder` 内の `cartVM.clearCart()` 経由) | ✅ 実装済 |
| IT-004 | active_order_banner (**再定義**) | 注文完了 → 「注文状況を確認する」ボタンで /order-status に遷移 | `authenticated` | integration_test | `integration_test/regression_test.dart` | 注文登録 1 回、OrderStatusScreen の AppBar title "注文状況" 到達 | ✅ 実装済 (再定義、下記 §6) |
| IT-005 | options_and_order | バーガーオプション (パティ・トッピング) と金額計算 | `authenticated` + `withOptions` fixture | integration_test | `integration_test/regression_test.dart` | ¥680→¥1280 (ダブル)→¥1430 (チェダー)、売切 "アボカド" tap 無効、total ¥1573 / tax ¥143 | ✅ 実装済 |
| IT-006 | pickup_and_order | pickup slot 選択 → 注文 → 完了画面に反映 | `authenticatedWithPickupSlots` | integration_test | `integration_test/regression_test.dart` | 11:30 満枠は非活性、12:00 選択 → Order.pickupAt が 12:00、完了画面に "受け取り予定：12:00" | ✅ 実装済 |
| IT-007 | mypage_and_signout | マイページ表示 → ログアウト → /onboarding | `authenticatedWithHistory` | integration_test | `integration_test/regression_test.dart` | プロフィール名表示、"📋 注文履歴" 描画、ログアウト確認ダイアログ → "/onboarding" | ✅ 実装済 |
| WT-001 | burger_detail_display | バーガー詳細の rating / calories / 材料 / タグ描画 | mock Burger | Widget Test | 既存 `test/widgets/` に追加提案 | 必須フィールドが描画される | 提案のみ (Phase 10+ で追加) |
| WT-002 | popular_badge | 人気バーガーに「人気」バッジ表示、非人気には非表示 | mock Burger ×2 | Widget Test | `test/widgets/burger_card_test.dart` | `find.text('人気')` が popular のみ (`findsOneWidget` vs `findsNothing`) | ✅ 実装済 (既存テスト強化) |
| WT-003 | category_filter | カテゴリ chip 切替で grid 絞り込み | mock Burger (複数 category) | Widget Test | 同上 | chip tap 後に別 category の商品が非表示 | 提案のみ (Maestro _disabled) |
| WT-004 | search_flow | 検索 debounce + 履歴 chip 復元 | SearchHistoryService Fake | Widget Test | 同上 | 入力 → debounce → ヒット, 空クエリ → 履歴 chip | 既存 `test/viewmodels/search_viewmodel_test.dart` で**ViewModel 層は網羅済** (重複実装せず、§7 参照) |
| WT-005 | invalid_email | メール形式バリデーション | — | Widget Test | `test/widgets/register_screen_test.dart` | `@` 無し → `'正しいメールアドレスを入力してください'` | ✅ 実装済 |
| WT-006 | short_password | 8 文字未満パスワードバリデーション | — | Widget Test | 同上 | 7 文字 → `'8文字以上で入力してください'` | ✅ 実装済 |
| WT-007 | password_mismatch | password と confirm 不一致バリデーション | — | Widget Test | 同上 | 不一致 → `'パスワードが一致しません'` | ✅ 実装済 |
| WT-008 | duplicate_registration | 同一メール再登録でサーバー例外 → UI エラー表示 | Fake UserRepository (register でエラー) | Widget Test | 同上 | Fake 例外文言が登録画面エラーバナーに表示 | ✅ 実装済 |
| WT-009 | wrong_password_login | パスワード誤りで login エラー → UI 表示 | Fake UserRepository (login でエラー) | Widget Test | 同上 | login モードでエラー文言表示 | ✅ 実装済 |
| ME-001 | happy_path (全体) | オンボーディング → 登録 → 商品 → カート → 注文完了 の black-box smoke | 実機 / Simulator (Mock 駆動) | Maestro (維持) | `.maestro/flows/happy_path.yaml` | 既存 Assertion を維持 | 変更なし (Phase 10 で tags 整理) |

## 3. 初期方針からの変更点と理由

| 項目 | 初期方針 | 変更 | 理由 |
|---|---|---|---|
| happy_path | Maestro Smoke のみ | Maestro + IT-003 両方 | IT-003 は "選択→カート追加→注文" に限定した高速な internal smoke。Maestro は onboarding を含む真の E2E として残す |
| active_order_banner | Integration Test | **IT-004 として再定義** | lib/presentation/screens/home/home_screen.dart の冒頭コメントで「インライン進行中注文バナーは全て取り除いた」と明記されており、Maestro が期待する "オーダー中" 文字列が現行コードに存在しない (task doc §15: 存在しない機能のテストは追加しない)。IT-004 は "注文完了画面 → /order-status 遷移" を代替検証、§6 参照 |
| wrong_password_login / duplicate_registration | Widget + Repository Test | **Widget Test 単独** で網羅 | 既存 `test/repositories/user_repository_test.dart` で `UserLoginFailedException` 等の API 例外経路は検証済み。Widget 層では Fake Repository が例外を返したとき UI にエラー文言が表示されるかだけを追加 (重複せず、§7 参照) |
| invalid_email / short_password / password_mismatch | Unit + Widget | Widget のみ | validator 関数は `RegisterScreen._InputField.validator` 内の inline closure で定義されており、自由関数に切り出されていない (リファクタしない方針)。Widget Test で入力 → バリデータ発火 → エラー表示まで一括検証するのが唯一の網羅手段 |

## 4. 既存 Unit / Widget Test との重複確認

既存 `test/` にあるものと重複しないことを確認:

- `test/viewmodels/auth_viewmodel_test.dart` — login/register の state 遷移: IT-001 とは責務が異なる (VM 単体 vs 画面統合) ので両立。
- `test/repositories/*` — API / Mock Repository のメソッド挙動: integration_test の Fake Repository とは責務が異なる。
- `test/widgets/burger_card_test.dart` — BurgerCard の描画: WT-001/002 の提案は BurgerDetailScreen を対象とするため重複せず。
- `test/router/signout_wire_test.dart` — sign-out リダイレクト: integration_test 側では `authenticated` fixture の初期ルートが `/home` であることを確認する範囲に留める。

## 5. Maestro 側の処遇 (Phase 10 の下準備)

本 PoC では `.maestro/` は**変更しない**。Phase 10 で以下を実施予定:

- `happy_path.yaml` に `tags: [smoke, critical]` を付与
- IT-001〜IT-007 で既に Flutter 側で検証された内容を Maestro から段階的に削除 (ただし削除前に `docs/testing/migration_report.md` で対応関係を明示)
- `_disabled` 配下の flow は integration_test で代替できたら完全削除、できないものは `_disabled/README.md` に理由を追記

## 6. active_order_banner の再定義について (IT-004)

Maestro `active_order_banner.yaml` は、注文確定後にホームに戻った際の "オーダー中 \<orderNumber\>" バナー表示を検証する flow である。しかし:

- 現行 `lib/presentation/screens/home/home_screen.dart` 冒頭コメントに「モバイル独自だったカテゴリ chip / カテゴリ別グリッド / 挨拶ヘッダー / インライン検索バー / **進行中注文バナー**は全て取り除いた」と明記
- `lib/` 全体で "オーダー中" 文字列を検索しても 0 件 (`grep -rn "オーダー中" lib/` の結果)
- MainShell の `MaterialBanner` は OrderStatusNotifier の **状態変化イベント** でのみ発火する別機構で、常駐バナーではない

task doc §15「既存仕様に存在しない機能を新規実装してまでテストケースを追加しないでください」に従い、IT-004 は実装存在機能である「OrderCompleteScreen → /order-status 遷移」を代替検証する。元 Maestro flow の整理方針は `migration_report.md` §未解決課題 を参照。

## 7. 重複排除記録 (Phase 9 で既存 test/ と重なるもの)

本 PoC で**追加しなかった**テストと、その検証を担っている既存テスト:

| 検証したい挙動 | 既存テストで網羅済 | 本 PoC での追加 |
|---|---|---|
| CartItem.subtotal (burgerPrice + optionsDelta × quantity) | `test/models/cart_item_test.dart` L53 | なし (重複回避) |
| CartItemOption.priceDelta 合計 | `test/models/cart_item_test.dart` L69, `test/repositories/cart_mock_options_test.dart` L50/83 | なし |
| SearchViewModel の 3 状態 (success / empty / error) | `test/viewmodels/search_viewmodel_test.dart` L58/80/91 | なし |
| 認証エラー → 例外クラス変換 (USER_LOGIN_FAILED / VALIDATION_FAILED / TOKEN_INVALID) | `test/repositories/user_repository_test.dart` L60/74, `test/services/auth_interceptor_test.dart` L174 | なし (Widget Test は "例外文言 → UI 表示" のみを担当) |
| Burger / Order / User JSON parsing | `test/models/*_test.dart` 一式 | なし |
| AuthStore onSignOut → setLoggedOut 配線 | `test/router/signout_wire_test.dart` | なし |
| OrderStatusNotifier の遷移イベント | `test/services/order_status_notifier_test.dart` | なし |
| AuthInterceptor の refresh + mutex | `test/services/auth_interceptor_test.dart` | なし |

**追加しなかった理由**:
- Model / Repository / Service / ViewModel の各層は既にカバレッジが十分
- Widget Test / Integration Test で "画面に表示される / 遷移する" といった新しい検証角度だけを足す
- 重複テストは保守コスト ×2、 CI 時間 ×2 を増やすだけで、障害検知力は上がらないため意図的に回避
