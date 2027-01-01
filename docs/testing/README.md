# docs/testing/ — JUNC Hamburger Club テスト戦略

`feature/integration_test_strategies` → `feature/integration-test-poc` にて、
Maestro 一本足のモバイル E2E 構成を、Flutter 公式 `integration_test` を軸にした
5 レイヤー構成に段階移行するための設計 / 実装記録。

## このディレクトリの読み方

| ファイル | 役割 | 読む順番 |
|---|---|---|
| [`current_test_audit.md`](current_test_audit.md) | Phase 0 現状調査 (Flutter / Maestro / CI 差分、既存 Semantics の棚卸し) | 1 |
| [`test_strategy.md`](test_strategy.md) | テスト戦略の全体像、5 レイヤーの責務分担 | 2 |
| [`test_scenario_matrix.md`](test_scenario_matrix.md) | 既存 Maestro 16 flow → Unit / Widget / integration_test / Maestro の再配置トレーサビリティ | 3 |
| [`integration_test_guide.md`](integration_test_guide.md) | integration_test の実行方法・新規追加手順 | 4 |
| [`fixture_design.md`](fixture_design.md) | TestScenario / Fake Repository / Provider Override の設計 | 5 |
| [`robot_pattern.md`](robot_pattern.md) | Robot の責務境界と追加方法 | 6 |
| [`flaky_test_prevention.md`](flaky_test_prevention.md) | pumpAndSettle を使わない非同期待機ポリシー | 7 |
| [`ci_architecture.md`](ci_architecture.md) | 3 レベル CI 構成 (Fast Feedback / Integration Smoke / Regression) の**実装仕様** | 8 |
| [`pr_187_disposition.md`](pr_187_disposition.md) | 既存 PR #187 の取扱い提案 (close + 機能吸収を推奨) | 9 |
| [`benchmark_results.md`](benchmark_results.md) | 計測計画 / ベンチ結果 (未計測項目は明示) | 10 |
| [`migration_report.md`](migration_report.md) | 既存 Maestro flow の移行状況サマリー | 11 |

## 本 PoC (`feature/integration-test-poc`) の実装範囲

Phase 0 〜 12 すべて実装:

- Phase 0〜6: Fixture / Fake / Robot / 非同期待機 / AppKeys
- Phase 7: integration_test smoke 3 本 (IT-001/002/003)
- Phase 8: integration_test regression 4 本 (IT-004/005/006/007)
- Phase 9: Widget Test 6 本 (register validator / error 5 + 人気バッジ negative 1)
- Phase 10: Maestro `tags: [smoke, critical]` を happy_path に、`broken` を active_order_banner に付与。`_disabled/README.md` を初版化
- Phase 11: `mobile.yml` にステップ別計測追加 / `mobile-integration.yml` (L2 Android) 新設 / `mobile-regression.yml` (L3 Android + iOS + Maestro smoke) 新設
- Phase 12: `scripts/benchmark_mobile_tests.sh` + `scripts/detect_flaky_tests.sh`
- PR #187 取扱い提案: close + 機能吸収 (案 A) を推奨 (`pr_187_disposition.md`)

### やっていないこと (次フェーズ)

- CI workflow の実機 run (Android Emulator / iOS Simulator の初回 boot を含む Level-2/3 の実測)
- Patrol の導入 (将来候補、`test_strategy.md` §5)
- `.maestro/flows/*.yaml` の個別削除 (本 PoC では tag 付与のみ、削除は別 PR)

### 本セッションでの検証結果 (Phase 0-9)

| 検証 | 結果 |
|---|---|
| `flutter pub get` | OK |
| `flutter analyze` | **No issues found** (Phase 7 / Phase 8-9 どちらも 0 件) |
| `flutter test` (Phase 9 後) | **111 / 111 passed** (既存 105 + 新規 Widget 6) |
| `flutter test integration_test/smoke_test.dart` (iPhone 17 Pro Max, iOS 26.5) | **3 / 3 passed** (実測 ~40〜60s, 個別 3〜6s) |
| `flutter test integration_test/regression_test.dart` (同上) | **4 / 4 passed** (実測 ~58s, 個別 2〜7s) |
| `scripts/benchmark_mobile_tests.sh --target widget --runs 3` | 3/3 pass, Median 21s / P95 23s (ローカル実測) |
| **CI Level-1** (`mobile.yml`) | 1 回目 **2m12s** / 2 回目 **1m24s** pass (cache 効果で 36% 短縮、目標 < 5 分 ✅) |
| **CI Level-2** (`mobile-integration.yml`) | 1 回目 **8m33s** (AVD cold) / 2 回目 **5m57s** (AVD snapshot cache hit, 30% 短縮、目標 < 10 分 ✅) |
| CI Level-3 (`mobile-regression.yml`) | マージ後に実測 (workflow_dispatch は default branch 配置が前提) |
| Maestro | 本セッションのスコープ外 (次 PR) |

integration_test の実機/Simulator 実行手順は [`integration_test_guide.md`](integration_test_guide.md) 参照。
