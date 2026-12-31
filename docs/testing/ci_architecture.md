# ci_architecture.md

Phase 11 で導入した 3 段階 CI 構成の仕様書。

## 1. 全体像

```mermaid
flowchart LR
  PR[Pull Request<br/>mobile 変更あり] --> L1[Level 1<br/>mobile.yml<br/>Ubuntu<br/>Unit + Widget + analyze]
  PR --> L2[Level 2<br/>mobile-integration.yml<br/>Ubuntu + Android Emulator<br/>integration_test smoke]
  SC[schedule<br/>nightly 03:00 JST] --> L3
  WD[workflow_dispatch] --> L3[Level 3<br/>mobile-regression.yml<br/>Android + iOS + Maestro]

  L1 --> MG{PR 必須<br/>チェック}
  L2 --> MG
  L3 -.not required.-> MG
```

各 workflow は `concurrency.cancel-in-progress: true` を設定済みで、PR への追加 push で古い run が自動 cancel される。

## 2. Level 1 — Fast Feedback (`mobile.yml`)

### 2.1 Trigger

- `push` on `main` (paths: `junc_hamburger_club_mobile/**`, `.github/workflows/mobile.yml`)
- `pull_request` (同 paths)

### 2.2 Job 構成

| Step | 目的 | キャッシュ |
|---|---|---|
| `actions/checkout@v7` | ソース取得 | — |
| `subosito/flutter-action@v2` | Flutter 3.50.0 pin + SDK + Pub cache | ✅ (flutter-action の `cache: true`) |
| `flutter pub get` | 依存解決 | 上記 cache 活用 |
| `flutter analyze` | 静的解析 | — |
| `flutter test --coverage` | Unit + Widget 全テスト + lcov | — |
| Coverage summary + upload | lcov.info を artifact (14 日保持) | — |
| **Write timing summary** | `$GITHUB_STEP_SUMMARY` に **ステップ別実測秒数** を書き出し | — |

### 2.3 目標 vs 実測

**実測**: PR #230 の 1 回目 (`actions/runs/53052965615`) と 2 回目 (`actions/runs/53056917195`) から取得。

| 指標 | 設計目標 | 1 回目 (cache cold) | **2 回目 (cache warm)** | 評価 |
|---|---:|---:|---:|---|
| 総実行時間 (job 全体) | **< 300s (5 分)** | 132s (2m12s) | **84s (1m24s)** | ✅ 目標達成 (warm で 36% 短縮) |
| Flutter setup | < 30s | 38s | **20s** | ✅ (Flutter SDK cache 効果) |
| `flutter pub get` | < 20s | 10s | **1s** | ✅ (Pub cache 効果) |
| `flutter analyze` | < 30s | 13s | 10s | ✅ |
| `flutter test --coverage` | < 180s | 42s | 38s | ✅ |
| Coverage summary | — | 10s | 8s | 参考値 |

キャッシュ戦略が意図通り機能していることを **2 run の実測差分**で確認。

### 2.4 Phase 11 で変更した点

1. `flutter-version: '3.50.0'` を明示 pin (従来は `channel: stable` のみで drift リスク)
2. `timeout-minutes: 15` を明示 (従来は未設定 = unlimited)
3. `$GITHUB_STEP_SUMMARY` に **ステップ別実測秒数** を出力

## 3. Level 2 — Integration Smoke (`mobile-integration.yml`)

### 3.1 Trigger

- `pull_request` (paths: `junc_hamburger_club_mobile/**`, `.github/workflows/mobile-integration.yml`)
- `workflow_dispatch`

### 3.2 Job 構成

```mermaid
flowchart TD
  C[checkout] --> K[Enable KVM]
  K --> J[Set up JDK 17]
  J --> GC[Gradle cache]
  GC --> F[Flutter 3.50.0 + Pub cache]
  F --> P[flutter pub get]
  P --> AV[AVD snapshot cache]
  AV -- miss --> AC[AVD 作成 cold boot]
  AC --> RT[integration_test smoke_test.dart<br/>on API 34 x86_64]
  AV -- hit --> RT
  RT --> SUM[Write timing summary]
  RT -. failure .-> AR[Upload integration logs]
```

### 3.3 キャッシュ戦略

| 対象 | 使う Action | key |
|---|---|---|
| Flutter SDK + Pub | `subosito/flutter-action@v2` | 内部で Flutter version + pubspec.lock hash |
| Gradle | `actions/cache@v4` | `${{ runner.os }}-gradle-${{ hashFiles('junc_hamburger_club_mobile/android/**/*.gradle*', 'junc_hamburger_club_mobile/android/**/gradle-wrapper.properties') }}` |
| AVD snapshot | `actions/cache@v4` + `reactivecircus/android-emulator-runner@v2` | `avd-api-34-x86_64` |

### 3.4 目標 vs 実測

**実測**: PR #230 の 1 回目 (`actions/runs/53052965718`) と 2 回目 (`actions/runs/53056917142`) から取得。

| 指標 | 設計目標 | 1 回目 (cold, cache miss) | **2 回目 (warm, AVD snapshot hit)** | 評価 |
|---|---:|---:|---:|---|
| 総実行時間 (job 全体) | < 600s (warm) / < 900s (cold) | 513s (8m33s) | **357s (5m57s)** | ✅ 目標達成 (warm で 30% 短縮) |
| Flutter setup | < 30s | 28s | 25s | ✅ |
| Gradle cache restore | — | 1s | 25s | ※ cache restore 自体のコスト |
| `flutter pub get` | < 20s | 9s | **0s** | ✅ (Pub cache hit) |
| AVD snapshot 作成 | 3〜5 分 | **98s (cold boot)** | **0s (skipped, cache hit)** | ✅ 100% 短縮 |
| Integration smoke test (AVD boot + 3 テスト実行) | — | 310s (5m10s) | **259s (4m19s)** | ✅ snapshot restore で 51s 短縮 |
| Post AVD cache | — | 26s | 0s | — (warm run は save 不要) |

**実データ要点**:
- AVD snapshot cache が意図通り機能 (98s → 0s)
- `Run integration smoke test` 内の AVD boot も snapshot 復元で短縮 (310s → 259s)
- Pub cache hit (9s → 0s)
- Flutter SDK cache は既に warm (cold でも 28s、warm 25s とほぼ変わらず = 1 回目で既に cache hit だった可能性)

### 3.5 なぜ Android を "必須" にするか

- iOS Simulator (macos-latest) は ubuntu-latest の **~10 倍コスト**
- integration_test の検証対象は Flutter / Riverpod / GoRouter で、プラットフォーム固有の挙動は少ない
- iOS 特有の問題 (キーボード / Semantics tree / PageView) は L3 で nightly にチェックする

## 4. Level 3 — Regression (`mobile-regression.yml`)

### 4.1 Trigger

- `schedule: cron '0 18 * * *'` (JST 03:00 nightly)
- `workflow_dispatch` (input: `run_full_maestro` を true にすると broken 除く全 Maestro flow を実行)

### 4.2 Job 構成 (matrix: Android / iOS)

```mermaid
flowchart LR
  subgraph Android Job [ubuntu-latest]
    A1[JDK 17 + Gradle cache] --> A2[Flutter + Pub cache]
    A2 --> A3[AVD cache]
    A3 --> A4[smoke_test.dart]
    A4 --> A5[regression_test.dart]
  end
  subgraph iOS Job [macos-latest]
    B1[Flutter + Pub cache] --> B2[CocoaPods cache]
    B2 --> B3[Boot iOS Sim + disable HW keyboard]
    B3 --> B4[smoke_test.dart -d sim]
    B4 --> B5[regression_test.dart -d sim]
    B5 --> B6[flutter build ios --simulator USE_MOCK=true]
    B6 --> B7[simctl install app]
    B7 --> B8[Maestro CLI 1.40.3]
    B8 --> B9["maestro test --include-tags=smoke"]
  end
```

### 4.3 バージョン固定

PR #187 の `maestro.yml` は **Flutter stable / Maestro latest** だった。Phase 11 ではすべて pin する:

| 項目 | 本 PoC での固定値 | 理由 |
|---|---|---|
| Flutter | `3.50.0` | `.fvmrc` と整合 |
| JDK | `17` (temurin) | Flutter 3.50 の推奨 |
| Android API | `34` (x86_64 / google_apis) | AVD snapshot の安定性 |
| Maestro CLI | `1.40.3` | 既知の `tags` 挙動が動くバージョン |
| macos runner | `macos-latest` | 追加の制約無し (Xcode default) |

### 4.4 目標 vs 実測

| 指標 | 設計目標 | 実測 |
|---|---:|---|
| Android regression | < 20 min | 未計測 (※1) |
| iOS regression (integration_test + Maestro smoke) | < 30 min | 未計測 (※1) |
| **Level-3 全体** | **< 30 min** | 未計測 (※1) |

**※1**: `workflow_dispatch` は **default branch (main) にワークフローファイルが存在することが前提** (GitHub Actions 仕様。feature branch から `gh workflow run` は HTTP 404)。本 PR マージ後の最初の nightly cron (JST 03:00) または manual dispatch で初回実測を取る。

**参考**: iOS Simulator (ローカル iPhone 17 Pro Max / iOS 26.5) での integration_test 実測:

| 実行 | 時間 | 結果 |
|---|---:|---|
| `flutter test integration_test/smoke_test.dart` (初回ビルド込) | 60s | 3/3 passed |
| `flutter test integration_test/regression_test.dart` (初回ビルド込) | 58s | 4/4 passed |
| 個別テスト平均 | 2〜7s | — |

ローカル実測を根拠に、CI の iOS job は build/install/CocoaPods cache 考慮しても 20〜25 分以内に収まると推定する。

Maestro smoke は `happy_path` 1 本のみで、L3 の時間を押し上げないことを狙う。
`workflow_dispatch` の `run_full_maestro=true` で全 flow 実行する際は上限を超える想定なので、
本 workflow の `timeout-minutes` を Android 45 分 / iOS 60 分に緩めている。

## 5. Flaky Test 検出

本 PoC では CI 内に組み込まず、`scripts/detect_flaky_tests.sh` で**手動実行**。

```bash
scripts/detect_flaky_tests.sh --target unit --runs 10
scripts/detect_flaky_tests.sh --target integration-smoke --device "iPhone 17 Pro Max" --runs 20
```

判定ロジック (同スクリプト内):
- **flaky**: N 回中 1 回以上 PASS + 1 回以上 FAIL
- **always fail**: 常に FAIL (= バグ扱い、flaky ではない)
- **stable**: 全 PASS

report は `build/flaky_report_<target>.md` に出力。CI にリトライを埋め込まない方針 (`docs/testing/flaky_test_prevention.md` §8)。

## 6. Benchmark

`scripts/benchmark_mobile_tests.sh` で**手動実行**。

```bash
scripts/benchmark_mobile_tests.sh --target widget --runs 10
scripts/benchmark_mobile_tests.sh --target integration-smoke --device emulator-5554 --runs 10
scripts/benchmark_mobile_tests.sh --target maestro-smoke --runs 5
```

出力: `build/benchmark_<target>.csv` + 標準出力のサマリ (Min / Median / P95 / Max / First Pass Rate)。

実測結果の集計は `docs/testing/benchmark_results.md` に書き戻す運用。

## 7. 既存 CI との関係

| 既存 workflow | 本 PoC での変更 | 変更理由 |
|---|---|---|
| `mobile.yml` | Flutter version pin + timing summary 追加 | Level 1 として最適化 |
| `mobile-fixture-sync.yml` | 変更なし | backend 契約 drift 検知の責務は変わらず |
| `qa-automation.yml` | 変更なし | API smoke/scenario は L1〜L3 と直交 |
| `backend-user-api.yml` / `backend-admin-api.yml` / `webfront.yml` | 変更なし | モバイル対象外 |
| `maestro.yml` (PR #187 / 別ブランチ) | **非統合**。本 PoC の L3 に機能を吸収 | 下記 §8 と `pr_187_disposition.md` 参照 |

## 8. PR #187 (`feature/ci-maestro-workflow`) の取扱い

詳細は [`pr_187_disposition.md`](pr_187_disposition.md) に記述。要点のみ:

- PR #187 の `maestro.yml` は **本 PoC の `mobile-regression.yml` が包含**
- PR #187 単独マージは **非推奨** (重複する workflow が並存し、CI コストが増える)
- 推奨: 本 PoC を main へマージ → PR #187 を close し、`_disabled/` 整理などの Maestro 単独論点だけを別 PR にリベースする

## 9. ローカル実行との共通化

| 作業 | ローカル | CI (Level) |
|---|---|---|
| analyze + unit/widget | `cd junc_hamburger_club_mobile && flutter analyze && flutter test` | L1 |
| integration smoke | `flutter test integration_test/smoke_test.dart -d <device>` | L2 (Android) / L3 (iOS) |
| integration regression | `flutter test integration_test/regression_test.dart -d <device>` | L3 |
| Maestro smoke | `maestro test --include-tags=smoke .maestro/flows` | L3 |
| flaky 検査 | `scripts/detect_flaky_tests.sh --target <t> --runs 20` | 手動のみ |
| ベンチ | `scripts/benchmark_mobile_tests.sh --target <t> --runs 10` | 手動のみ |

CI とローカルの乖離を抑えるため、全て Flutter / Maestro のバージョンは `3.50.0` / `1.40.3` に揃える。
