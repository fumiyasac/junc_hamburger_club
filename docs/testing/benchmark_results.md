# benchmark_results.md

## 1. ステータス (本 PoC 時点)

**部分的に実測済**。CI 側の実測は workflow 実行後に `$GITHUB_STEP_SUMMARY` を書き戻す。

計測実行は "高額な CI リソース消費につながる大量実行を通常の Pull Request に組み込まない" (task doc §21.5) 方針に従い、`workflow_dispatch` 経由の手動実行を想定する。

### 実測済 (2027-01-01, ローカル)

| 項目 | ランナー | 実測 |
|---|---|---|
| `flutter test` 全体 (111 本) | ローカル (M-series Mac, Flutter 3.50.0) | **17s** |
| `scripts/benchmark_mobile_tests.sh --target widget --runs 3` | 同上 | Min 20s / Median **21s** / P95 23s / Max 23s |
| `flutter test integration_test/smoke_test.dart` (IT-001〜003) | iPhone 17 Pro Max (iOS 26.5) | 初回ビルド込 **~60s**、個別 3〜6s、**3/3 passed** |
| `flutter test integration_test/regression_test.dart` (IT-004〜007) | 同上 | 初回ビルド込 **~58s**、個別 2〜7s、**4/4 passed** |

### 実測済 (2027-01-01, GitHub Actions / PR #230)

#### 1 回目 (cache cold)

| 項目 | ランナー | 実測 | 目標 |
|---|---|---:|---:|
| **L1 total** (`mobile.yml`) | ubuntu-latest | **132s (2m12s)** | < 300s ✅ |
| L1 Flutter setup | 同上 | 38s | < 30s △ |
| L1 flutter pub get | 同上 | 10s | < 20s ✅ |
| L1 flutter analyze | 同上 | 13s | < 30s ✅ |
| L1 flutter test --coverage | 同上 | 42s | < 180s ✅ |
| **L2 total** (`mobile-integration.yml`) | ubuntu-latest + Android API 34 | **513s (8m33s)** | < 900s (cold) ✅ |
| L2 AVD snapshot cold boot | 同上 | 98s (1m38s) | 3〜5 分 ✅ 想定より速い |
| L2 integration smoke (AVD boot + 3 tests) | 同上 | 310s (5m10s) | — |

#### 2 回目 (cache warm — AVD snapshot cache hit)

| 項目 | ランナー | 1 回目 | **2 回目** | 短縮率 |
|---|---|---:|---:|---:|
| **L1 total** | ubuntu-latest | 132s | **84s (1m24s)** | **-36%** ✅ 目標 < 300s を楽に達成 |
| L1 Flutter setup | 同上 | 38s | 20s | -47% (SDK cache) |
| L1 flutter pub get | 同上 | 10s | 1s | -90% (Pub cache) |
| L1 flutter test | 同上 | 42s | 38s | -10% |
| **L2 total** | ubuntu-latest + Android API 34 | 513s | **357s (5m57s)** | **-30%** ✅ warm で < 600s を達成 |
| L2 flutter pub get | 同上 | 9s | 0s | -100% (Pub cache hit) |
| L2 AVD snapshot 作成 | 同上 | 98s | 0s (skipped) | -100% (snapshot cache hit) |
| L2 integration smoke | 同上 | 310s | 259s | -16% (snapshot restore で AVD boot 短縮) |

**キャッシュ効果まとめ**: AVD snapshot cache (98s → 0s) + Pub cache (10s → 0s + 9s → 0s) + Flutter SDK cache (38s → 20s) が意図通り動作。cold → warm で L1 は -48s、L2 は -156s (2m36s) の短縮。

### 未計測 (マージ後に取得)

- CI Level-3 (`mobile-regression.yml`) iOS job + Android job (workflow_dispatch は default branch 配置が前提のため、マージ後に初回 nightly または手動 dispatch で取得)
- Maestro smoke 単体 (L3 内) 実行時間
- 初回成功率 (20〜30 run での統計) — `scripts/benchmark_mobile_tests.sh --runs 20` + `scripts/detect_flaky_tests.sh` を macOS + Android emulator 環境で回したもの

## 2. 比較対象

| ID | Framework | シナリオ |
|---|---|---|
| B-M-001 | Maestro | existing_user_login (1 flow) |
| B-M-002 | Maestro | cart_quantity_and_clear (1 flow) |
| B-M-003 | Maestro | happy_path (全体) |
| B-I-001 | integration_test | IT-001 ログイン |
| B-I-002 | integration_test | IT-002 カート数量変更 |
| B-I-003 | integration_test | IT-003 注文完了 |
| B-W-001 | Widget Test | 入力バリデーションのみ (将来追加) |

本 PoC では `B-I-*` のテスト本体は実装済み (`integration_test/smoke_test.dart`)。
計測の仕組み (繰り返し実行 + 集計) は未実装。

## 3. 計測項目

task doc §21.3 に沿う:

- 総実行時間 / SDK セットアップ / 依存ライブラリ取得 / ビルド / 端末起動 / アプリ起動 / テスト本体
- 初回成功率 / 最終成功率 / リトライ回数 / タイムアウト回数
- 平均 / 中央値 / P95 / 最小 / 最大
- Cold Start と Warm Start を分けて評価

## 4. 出力形式案

```
| Framework | Scenario | Platform | Runs | Passed | Failed | First Pass Rate | Median | P95 |
|---|---|---|---:|---:|---:|---:|---:|---:|
| Maestro | existing_user_login | iOS Sim 17.5 | — | — | — | — | — | — |
| integration_test | IT-001 | Android 34 | — | — | — | — | — | — |
```

CI の artifact として JSON / CSV も併用予定。

## 5. 計測スクリプト (Phase 12 で実装済)

### 5.1 `scripts/benchmark_mobile_tests.sh`

```bash
scripts/benchmark_mobile_tests.sh --target widget --runs 10
scripts/benchmark_mobile_tests.sh --target integration-smoke --device "iPhone 17 Pro Max" --runs 10
scripts/benchmark_mobile_tests.sh --target integration-regression --device emulator-5554 --runs 10
scripts/benchmark_mobile_tests.sh --target maestro-smoke --runs 5
```

出力:
- 標準出力に `Min / Median / P95 / Max / First Pass Rate` のサマリ
- `build/benchmark_<target>.csv` に `run_index, elapsed_sec, exit_code, timestamp` の時系列

内部仕様:
- 繰り返し実行は同一 shell セッションのため Cold vs Warm の区別はしない (別 shell で手動分離が必要)
- 失敗 run は exit_code != 0 として CSV に記録、統計は "完走した run" に偏る旨を自動で warning 出力

### 5.2 `scripts/detect_flaky_tests.sh`

```bash
scripts/detect_flaky_tests.sh --target unit --runs 10
scripts/detect_flaky_tests.sh --target integration-smoke --device "iPhone 17 Pro Max" --runs 20
```

判定ロジック:
- **flaky**: N 回中 1 回以上 PASS + 1 回以上 FAIL
- **always fail**: 全 FAIL (バグ、flaky とは区別)
- **stable**: 全 PASS

出力: `build/flaky_report_<target>.md` に Markdown テーブル。
`flutter test --reporter=json` の NDJSON を jq でパースし、`testStart` で id → name を解決後 `testDone` の `result` を集計する。

## 6. 本 PoC で実行できなかった計測

- 実機 / Simulator 上での繰り返し計測 (20〜30 回) — PoC 範囲外
- Maestro vs integration_test の "同じ検証をしたときの時間差" — 計測スクリプト未実装
- CI 上での Cold / Warm Start 差分 — ワークフロー新設前

数値を捏造せず、未計測であることを明示する (task doc §21.5)。

## 7. 期待される傾向 (仮説レベル)

実測前の仮説のみを記す。確定事項として扱わない:

- integration_test は Maestro の 2〜4 倍速い (既存の Maestro 25〜45 分 / 13 flow、 平均 2〜3 分/flow に対し、integration_test は Fake Repository により初期化が速く 10〜30 秒/case を想定)
- 初回成功率は integration_test ≥ 99%、Maestro は 85〜95% (現状の "16 本中 1〜2 本が flaky" を踏襲した仮定)
- CI の "ユーザー登録繰り返し" コストが Fixture で消えるため、13 本相当の実行時間が **圧倒的に短縮** される見込み

Phase 12 でこれらを実測し、`migration_report.md` に確定値を書き戻す。
