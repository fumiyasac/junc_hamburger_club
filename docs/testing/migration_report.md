# migration_report.md

本 PoC (`feature/integration-test-poc`, base = `feature/integration_test_strategies` @ `fd365049`) で実施した変更の総括と、残課題。

## 1. 変更の全体像

```mermaid
graph LR
  subgraph Before
    M[Maestro 15 active + 1 disabled]
    U[test/ 既存 Unit/Widget 28 本]
  end

  subgraph After
    M2[Maestro 15 active (変更なし)]
    U2[test/ 既存 (変更なし)]
    IT[integration_test/ 新設<br/>PoC 3 本]
    AK[lib/core/constants/app_keys.dart]
    PRT[本番 Widget に ValueKey 追加のみ]
  end

  M --> M2
  U --> U2
  IT -. 代替候補 .-> M2
```

## 2. 既存 Maestro Flow の移行状況

| 既存 Flow | 移行先 | ステータス | 検証内容 |
|---|---|---|---|
| happy_path | Maestro (維持) + 部分的に IT-003 | 維持 + 移行開始 | onboarding 〜 注文完了。IT-003 は後半 (ログイン後 → 完了) のみを担当 |
| existing_user_login | integration_test IT-001 | ✅ 実装済 | 登録済みユーザーログイン → /home |
| cart_quantity_and_clear | integration_test IT-002 | ✅ 実装済 | カート +/- / 全削除 |
| active_order_banner | integration_test IT-004 (**再定義**) | ✅ 実装済 | lib/ 側で "オーダー中" バナーは撤去済 (§11 未解決課題参照)。代わりに「注文完了 → /order-status 遷移」を検証 |
| options_and_order | integration_test IT-005 | ✅ 実装済 | オプション選択で価格 ¥680→¥1280→¥1430、売切 tap 無効、total ¥1573 |
| pickup_and_order | integration_test IT-006 | ✅ 実装済 | 11:30 (満枠) 非活性、12:00 選択 → pickupAt 反映 |
| mypage_and_signout | integration_test IT-007 | ✅ 実装済 | 注文履歴表示、ログアウト確認ダイアログ → /onboarding |
| burger_detail_display | Widget Test (提案のみ) | 提案 (Phase 10+) | 価格 / カロリー / 材料描画 |
| popular_badge | Widget Test (`burger_card_test.dart`) | ✅ **強化済** | isPopular=true / false それぞれで "人気" バッジの findsOneWidget / findsNothing を assert |
| search_flow | Widget Test | 既存 `test/viewmodels/search_viewmodel_test.dart` と**重複回避**。本 PoC では追加せず | — (test_scenario_matrix.md §7 参照) |
| category_filter (disabled) | Widget Test (提案のみ) | 提案 | カテゴリ chip 絞り込み |
| invalid_email | Widget Test (`register_screen_test.dart`) | ✅ **実装済** | `@` 無し → "正しいメールアドレスを入力してください" |
| short_password | Widget Test (同上) | ✅ **実装済** | 7 文字 → "8文字以上で入力してください" |
| password_mismatch | Widget Test (同上) | ✅ **実装済** | 不一致 → "パスワードが一致しません" |
| duplicate_registration | Widget Test (同上) | ✅ **実装済** | Fake 例外文言が画面エラーバナーに表示 |
| wrong_password_login | Widget Test (同上) | ✅ **実装済** | login モードで Fake 例外文言が表示 |

## 3. 新規作成ファイル一覧

| ファイル | 役割 | 作成理由 |
|---|---|---|
| `docs/testing/README.md` | 目次 | 各設計 doc の位置づけ |
| `docs/testing/current_test_audit.md` | Phase 0 調査結果 | 現状理解 |
| `docs/testing/test_strategy.md` | 戦略全体像 | 5 レイヤー責務の記述 |
| `docs/testing/test_scenario_matrix.md` | トレーサビリティ | Flow ↔ Layer の対応 |
| `docs/testing/integration_test_guide.md` | 実行方法 | 開発者向けガイド |
| `docs/testing/fixture_design.md` | Fixture / DI 設計 | PoC の肝 |
| `docs/testing/robot_pattern.md` | Robot 設計 | 可読性 |
| `docs/testing/flaky_test_prevention.md` | 非同期待機ポリシー | pumpAndSettle 禁止理由 |
| `docs/testing/ci_architecture.md` | CI 構成 (Phase 11 設計) | 将来方針 |
| `docs/testing/benchmark_results.md` | 計測計画 (未実測) | 透明性 |
| `docs/testing/migration_report.md` | この文書 | サマリー |
| `junc_hamburger_club_mobile/lib/core/constants/app_keys.dart` | ValueKey 集約 | integration_test から掴む Key |
| `junc_hamburger_club_mobile/integration_test/smoke_test.dart` | エントリーポイント | PoC 3 本 |
| `junc_hamburger_club_mobile/integration_test/fixtures/*.dart` (4) | 固定テストデータ | 日時 / 乱数非依存 |
| `junc_hamburger_club_mobile/integration_test/fakes/fake_repositories.dart` | Fake Repository 群 | Provider override 用 |
| `junc_hamburger_club_mobile/integration_test/helpers/test_environment.dart` | TestScenario / Fake インスタンス管理 | シナリオ切替 |
| `junc_hamburger_club_mobile/integration_test/helpers/test_app.dart` | createTestApp() | ProviderScope + Router |
| `junc_hamburger_club_mobile/integration_test/helpers/tester_extension.dart` | 状態ベース wait helper | pumpAndSettle 代替 |
| `junc_hamburger_club_mobile/integration_test/robots/*.dart` (6) | Robot | 画面操作の抽象化 |

## 4. 変更ファイル一覧 (本番コード)

| ファイル | 変更内容 | 本番への影響 |
|---|---|---|
| `junc_hamburger_club_mobile/pubspec.yaml` | `dev_dependencies.integration_test` 追加 | **影響なし** (dev 依存のみ) |
| `junc_hamburger_club_mobile/lib/presentation/screens/onboarding/register_screen.dart` | AppKeys import + submit ボタンと mode toggle ボタンに `key:` 追加 | **影響なし** (Key 追加は state 保持範囲が同じ widget のため挙動不変) |
| `junc_hamburger_club_mobile/lib/presentation/screens/home/home_screen.dart` | AppKeys import + BurgerCard に `key: AppKeys.burgerCard(id)` 追加 | **影響なし** |
| `junc_hamburger_club_mobile/lib/presentation/screens/home/burger_detail_screen.dart` | AppKeys import + Add-to-cart ボタンに `key:` 追加 | **影響なし** |
| `junc_hamburger_club_mobile/lib/presentation/screens/cart/cart_screen.dart` | AppKeys import + 4 ボタン / 2 ジェスチャーに `key:` 追加 | **影響なし** |
| `junc_hamburger_club_mobile/lib/presentation/screens/cart/order_complete_screen.dart` | AppKeys import + Scaffold / ホーム戻るボタンに `key:` 追加 | **影響なし** |

## 5. 本番コードに加えた変更の一覧 (Key 追加)

計 11 箇所:

- `RegisterScreen._submit` ボタン → `AppKeys.authSubmitButton`
- `RegisterScreen._toggleMode` ボタン → `AppKeys.authModeToggleButton`
- `BurgerCard` on `HomeScreen` → `AppKeys.burgerCard(id)`
- `BurgerDetailScreen` add-to-cart ボタン → `AppKeys.burgerDetailAddToCartButton`
- `CartScreen` 「すべて削除」ボタン → `AppKeys.cartClearAllButton`
- `CartScreen` 削除確認ダイアログの確定ボタン → `AppKeys.cartClearConfirmButton`
- `CartScreen` 注文する (submit) ボタン → `AppKeys.cartSubmitOrderButton`
- `_CartItemCard` decrement ジェスチャー → `AppKeys.cartItemDecrement(burgerId)`
- `_CartItemCard` increment ジェスチャー → `AppKeys.cartItemIncrement(burgerId)`
- `OrderCompleteScreen` Scaffold → `AppKeys.orderCompleteScreen`
- `OrderCompleteScreen` ホーム戻るボタン → `AppKeys.orderCompleteBackHomeButton`

**既存の Semantics(identifier: ...) は 1 件も削除していない**。Maestro 用の a11y tree ベース識別子と、integration_test 用の ValueKey を**役割分離**した。

## 6. テスト実行結果

| テスト種別 | 実行数 | 成功 | 失敗 | 未実行 | 備考 |
|---|---:|---:|---:|---:|---|
| `flutter pub get` | 1 | 1 | 0 | 0 | integration_test dev 依存を含めて解決成功 |
| `flutter analyze` | Phase 7/8-9 各 1 回 | 2 | 0 | — | **No issues found** (2 回とも) |
| `flutter test` (Phase 7 時点) | **105** | **105** | 0 | 0 | 既存テストの回帰なし。ValueKey 追加の影響なし |
| `flutter test` (Phase 9 後) | **111** | **111** | 0 | 0 | 既存 105 + 新規 Widget 6 本 (RegisterScreen validator×3, error×2, popular badge off) 全てパス |
| `flutter test integration_test/smoke_test.dart` (iOS Sim 26.5 / iPhone 17 Pro Max) | **3** | **3** | 0 | 0 | **実機 Simulator で実測済**。初回ビルド込 ~1 分、2 回目以降 ~40s。個別テスト 3〜6s |
| `flutter test integration_test/regression_test.dart` (iOS Sim 同上) | **4** | **4** | 0 | 0 | **実機 Simulator で実測済**。初回ビルド込 ~58s、個別テスト 2〜7s |
| `scripts/benchmark_mobile_tests.sh --target widget --runs 3` | 3 | 3 | 0 | 0 | **実測**: Median 21s / P95 23s / Min 20s / Max 23s (Flutter 3.50.0 / ローカル M-シリーズ Mac) |
| **CI L1 `mobile.yml` (PR #230)** | 1 | 1 | 0 | 0 | **実測 2m12s** / 目標 < 5 分 ✅ / Flutter setup 38s + pub 10s + analyze 13s + test 42s |
| **CI L2 `mobile-integration.yml` (PR #230, Android cold snapshot)** | 1 | 1 | 0 | 0 | **実測 8m33s** / 目標 < 10 分 ✅ / AVD cold boot 98s + integration smoke 310s |
| CI L3 `mobile-regression.yml` | — | — | — | — | workflow_dispatch は default branch にファイルが必要。マージ後に初回計測 |
| Maestro | 0 | — | — | — | 本 PoC スコープ外 |

ディスク容量を確保 (`flutter clean` + `~/.pub-cache/_temp` 削除等) した上で、
以下を再実行することを推奨:

```bash
cd junc_hamburger_club_mobile
flutter analyze                                   # 0 件になることを確認
flutter test                                      # 既存 unit/widget の回帰
flutter test integration_test/smoke_test.dart -d <device-id>
```

## 7. CI 改善結果

| 指標 | 改善前 | 改善後 | 改善率 | 計測条件 |
|---|---:|---:|---:|---|
| Fast Feedback CI (mobile.yml) | ~2〜3 min | 変更なし | — | 本 PoC で mobile.yml に変更なし |
| Integration Smoke CI | 無し | 未構築 (Phase 11) | — | 設計のみ |
| Maestro CI | 25〜45 min (別ブランチ) | 変更なし | — | 本 PoC で maestro.yml に変更なし |

数値は現時点で未改善。integration_test への移行後の実測は Phase 12 を待つ。

## 8. Flaky Test への対策

- `pumpAndSettle` を**使用しない** (理由は `flaky_test_prevention.md` §2)
- `tapWhenReady` / `waitForWidget` / `waitForText` の状態ベース helper を用意
- 固定時間 `Future.delayed` を書かない
- Fake Repository が例外を直接返すので、HTTP の瞬断のような flakiness が理論上入らない
- `TestScenario` 別に Fake を**毎回 new** するので、シングルトン経由の汚染なし

## 9. 未解決課題

1. 実機 / Simulator での `flutter test integration_test/smoke_test.dart` / `regression_test.dart` 実行は未完了。本 PoC は静的に完成しており、環境面の未検証ポイントが残る
2. Patrol の正式評価、Phase 10〜12 の実装 (Maestro 整理 / CI 構成 / ベンチマーク実測) は後続 PR
3. `main.dart` の `ProviderScope.overrides: [userRepositoryProvider,]` (= 無効な記述、本番挙動には影響なし) を本 PoC では触っていない。別 PR で整理を提案
4. 動的 Semantics identifier (`register_submit_button` ↔ `login_submit_button`) は Maestro 側の課題として**残置**。integration_test は AppKeys で回避できたが Maestro では flaky のまま
5. 既存 Semantics の `search_history_チーズ` のような日本語 identifier は `app_keys.dart` に取り込まなかった。Phase 10 で Maestro 整理と併せて再評価
6. **Maestro `active_order_banner.yaml` は実装存在しない挙動 ("オーダー中" バナー) を検証している** ため、Phase 10 で `_disabled/` 送り or 削除を提案 (IT-004 が代替検証済)
7. `BurgerDetailScreen` のレンダリング Widget Test (rating / calories / ingredients) は提案のみで未実装。Phase 10+ で追加検討

## 10. 今後の拡張方針

- Phase 8: IT-004〜IT-007 を `regression_test.dart` に追加
- Phase 9: Widget Test を `test_scenario_matrix.md` の WT-001〜006 で肉付け
- Phase 10: Maestro を `happy_path` + `tags: smoke` に縮退、`_disabled/` 整理
- Phase 11: `.github/workflows/mobile-integration.yml` + `mobile-regression.yml` 追加、`actionlint` での検証
- Phase 12: `scripts/benchmark_mobile_tests.sh` 実装 → 20〜30 回計測 → `benchmark_results.md` に実測値を書き込み

## 11. レビュー時に重点確認すべき箇所

1. `lib/core/constants/app_keys.dart` + 本番 Widget への ValueKey 追加が UI / 状態保持に悪影響していないか (Widget 継承チェーンで state が破棄される Key 変更ではないか)
2. `integration_test/helpers/test_app.dart` が `_App` と同じ順序 (post-frame で `setLoggedIn`) を踏襲しているか
3. `FakeOrderRepository.createOrderCalled` が本当に重複登録を検知できるか (= IT-003 で "同じ submit を 2 回誤爆しても 1 回だけ" を assert できるか)
4. `AuthRobot._textFieldBySemanticsIdentifier` が register ↔ login モード切替後も同じ identifier を掴めるか (`register_email_field` は両モードで使い回されている)
5. `pumpAndSettle` が本 PoC 全体で 1 回も使われていないこと (`grep -rn pumpAndSettle integration_test/` が 0 件)
