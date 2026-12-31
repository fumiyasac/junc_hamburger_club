# PR #187 (`feature/ci-maestro-workflow`) の取扱い提案

## 1. PR #187 の目的と内容

- タイトル: `ci: Maestro E2E を GitHub Actions で実行する workflow を追加 (Issue #31)`
- State: OPEN (本 PoC 着手時点)
- 追加物:
  1. `.github/workflows/maestro.yml` (macOS runner で Maestro CLI を使って全 flow を実行)
  2. `.maestro/config.yaml` に `executionOrder` を追加 (16 flow の実行順を固定)
  3. 複数の `.maestro/flows/*.yaml` を "iOS Simulator + XCUITest の a11y tree 制約" に合わせて書き換え (全 48 ファイル / +1393 行)
  4. `.maestro/flows/_disabled/` に 3 flow (existing_user_login / duplicate_registration / wrong_password_login) を退避

## 2. 本 PoC との重複

| 機能 | PR #187 | 本 PoC (Phase 11) |
|---|---|---|
| iOS Simulator 上でのアプリ起動 | `maestro.yml` (単独 workflow) | `mobile-regression.yml` の iOS job |
| Flutter SDK / Pub cache | `subosito/flutter-action@v2` (channel: stable) | 同じ action、`flutter-version: 3.50.0` に pin |
| `flutter build ios --simulator --dart-define=USE_MOCK=true` | あり | あり (本 PoC も同一方針) |
| `simctl install` | あり | あり |
| `defaults write ConnectHardwareKeyboard false` | あり | あり (本 PoC で PR #187 の知見を引用) |
| Maestro CLI セットアップ | `curl -Ls https://get.maestro.mobile.dev \| bash` (version unpinned) | `MAESTRO_VERSION=1.40.3` を env で固定 |
| 実行対象 | `maestro test .maestro/flows` (= 全 active flow、 `broken` タグ未サポート) | `maestro test --include-tags=smoke` (nightly) または `--exclude-tags=broken` (dispatch) |
| Trigger | `pull_request` + `push on main` + `workflow_dispatch` | `schedule`(nightly) + `workflow_dispatch` |
| PR 必須チェックへの影響 | **PR で 25〜45 分の Maestro job が走る**: 既知の 1〜2 本 flaky により false positive リスク | **PR 必須チェックではない** (nightly のみ)。PR 検証は Level-2 Android integration_test (≤10 分) が担う |

## 3. PR #187 単独マージのリスク

1. **CI 時間の二重負荷**: PR #187 を取り込むと `maestro.yml` + 本 PoC の `mobile-regression.yml` が並存し、PR 毎に 25〜45 分 + 30 分の macOS runner を消費する
2. **flaky による false positive**: 現状 1 run につき 1〜2 本の flaky がランダムに発生 (`e2e_experience_report.md`)。これを PR 必須チェックにすると "正しい変更も 15〜20% の確率で reject される"
3. **バージョン drift**: Flutter stable + Maestro latest の **unpinned** 構成で、CI 側だけ sudden break する可能性 (ローカルは `.fvmrc` で固定済み)
4. **`active_order_banner.yaml` の問題**: lib/ 側の `オーダー中` 文言が既に撤去されているため、PR #187 の構成でこの flow を含めると**恒常的に失敗する** (Phase 10 で `tags: [broken]` 付与、本 PoC で初めて記録)

## 4. 選択肢 (3 案)

### 案 A (推奨): PR #187 を **close**、`mobile-regression.yml` に機能吸収

**本 PoC マージ後に PR #187 を close する。**

- 保持する価値: ① iOS Simulator UDID 自動選択ロジック、② ハードウェアキーボード無効化、③ `USE_MOCK=true` build。
  これら全ては**本 PoC の `mobile-regression.yml` に移植済**。
- Maestro 側の yaml 書き換え差分 (48 ファイル / +1393 行) は**既に main にマージ済み** (git log 上 `b182d031` = `feature/add_webfront_tests` から統合され、`feature/integration_test_strategies` にも反映)。
- したがって PR #187 を close しても、Maestro 側の資産 (Semantics 書き換え / `_disabled/`) は失われない。
- close 時のコメントで `pr_187_disposition.md` へのリンクを添え、本 PoC が後継である旨を明記する。

**メリット**:
- CI コスト重複を避けられる
- PR 必須チェックの安定性が高い (Android integration_test のみ必須、Maestro は nightly)
- バージョン pin 済で drift リスクなし

**デメリット**:
- PR #187 作者へのリスペクトとして、吸収した機能を `mobile-regression.yml` のコメントで明示する必要あり (本 PoC で実施済)

### 案 B: PR #187 を **リベース + スコープ縮小** して別目的でマージ

PR #187 の `.github/workflows/maestro.yml` 部分だけを削除し、残った Maestro 側の変更 (yaml 書き換え / `_disabled/README.md` 初版) を別 PR として維持する。

**メリット**:
- PR #187 の作者の初期貢献が記録として残る

**デメリット**:
- 現時点で PR #187 の Maestro yaml 書き換えは**既に main へ別経路 (他の PR 経由) で反映済み**であり、リベースすると空 PR になる可能性が高い
- 本 PoC Phase 10 の `tags:` 追加と競合する

### 案 C: PR #187 を **そのままマージ** して本 PoC の `mobile-regression.yml` と並存させる

**非推奨**。上記 §3 のリスクが全て顕在化する。

## 5. 推奨アクション

**案 A を採用する**。具体的な手順:

1. 本 PoC (`feature/integration-test-poc`) を main にマージ
2. PR #187 に以下のコメントを付けて close:
   > 本 PR の Maestro workflow は `feature/integration-test-poc` でマージされた `.github/workflows/mobile-regression.yml` に統合されました。具体的には iOS Simulator UDID 自動選択・ハードウェアキーボード無効化・USE_MOCK build の 3 点を引用し、さらに:
   > - Trigger を PR 毎 → nightly schedule に変更 (PR 必須チェック化による flaky 誘発を回避)
   > - Flutter / Maestro CLI バージョンを pin
   > - `tags: smoke` で happy_path のみに絞り、残りは `workflow_dispatch` 時の opt-in
   > に拡張しています。詳細は `docs/testing/pr_187_disposition.md` を参照してください。
3. PR #187 作者に case-by-case で Credit を記録 (commit message / CHANGELOG)

## 6. 本 PoC で引き継いだ PR #187 の設計

本 PoC `mobile-regression.yml` の iOS job は PR #187 から以下を引用している (コメントで明記):

```yaml
# PR #187 由来:
#   - defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
#   - UDID=$(xcrun simctl list devices available -j | jq -r ...)
#   - flutter build ios --simulator --debug --dart-define=USE_MOCK=true
#   - xcrun simctl install "$UDID" build/ios/iphonesimulator/Runner.app
```

これらは本 PoC で**再発明したものではなく**、PR #187 の試行錯誤の結果を取り込んだものです。
PR #187 を close する場合でも、これらのコメントで作者の貢献が workflow 内に残ります。

## 7. 判断を保留する場合の暫定運用

もしマージ順を逆にせざるを得ない (= PR #187 が先にマージされる) 場合:

- **本 PoC では `mobile-regression.yml` を追加しない** で、PR #187 の `maestro.yml` を L3 として扱う。ただし以下の変更を PR #187 側に追加する:
  - `pull_request` trigger を削除 (PR 必須化を解除)
  - `schedule` trigger を追加
  - Flutter / Maestro version pin
  - `--include-tags=smoke` 化
- その後、Android integration_test 用の `mobile-integration.yml` のみを別 PR で追加する。

この順序でも最終状態は同じになるが、本 PoC の構造 (= `mobile-regression.yml` が iOS + Android + Maestro を 1 workflow で扱う) の方が運用上の重複排除が利くため、**案 A の順序 (本 PoC → PR #187 close) を推奨**する。
