# test_strategy.md — テスト戦略

## 1. 背景

これまで本プロジェクトのモバイル E2E は Maestro 16 flow で構成されてきた。
運用上の問題点:

- GitHub Actions 実行時間 25〜45 分
- 16 本中 3 本を `_disabled/` に退避。残り 13 本でも**同一コードで実行毎に 1〜2 本が間欠失敗**
- 失敗箇所の原因が iOS Simulator + XCUITest の Accessibility Tree 連携に依存し、特定が困難
- `onboarding_to_register` の PageView スワイプ、動的 Semantics identifier (`register_submit_button` ↔ `login_submit_button`)、ユーザー登録繰り返しのコストが flaky と実行時間の主因
- Maestro で UI を安定化させるために本番 Widget に **48 ファイル / +1393 行の Semantics identifier 書き換え** (#187 相当) を強いられた

参照: `e2e_experience_report.md` / `qa_findings_backlog.md`。

## 2. 戦略の基本方針

テストを 5 レイヤーに分け、**各レイヤーが得意な検証だけを担わせる**。

```mermaid
graph TD
  UT[Unit Test<br/>validator / 金額計算 / enum]
  WT[Widget Test<br/>画面 1 枚の Loading/Success/Empty/Error]
  IT[Integration Test<br/>画面間遷移 / ViewModel 統合]
  MA[Maestro<br/>Black-box Smoke]
  AP[API/System Integration<br/>scripts/smoke.sh]

  UT --> WT --> IT --> MA
  AP -.-> MA
```

| レイヤー | 目的 | 速度 | 実行環境 | 代表ツール |
|---|---|---|---|---|
| Unit Test | 純粋ロジックの検証 | 秒 | Dart VM | `flutter test test/` |
| Widget Test | 画面 1 枚の描画・入力・バリデーション | 秒 | Flutter test harness (headless) | 同上 |
| Integration Test | 複数画面 / 複数 ViewModel が連動した "1 ユーザーフロー" | 分 | 実機 / Simulator / Emulator | `flutter test integration_test/` |
| Maestro Smoke | プラットフォーム (キーボード / 遷移 / 本物の a11y tree) を含めた Black-box | 分〜10 分 | Simulator / Emulator | `maestro test` |
| API / System | バックエンド疎通 + 業務フロー (注文登録まで) | 5〜15 分 | docker compose | `scripts/smoke.sh` / `scripts/scenario_test.sh` |

## 3. 各レイヤーの責務境界

### 3.1 Unit Test

- Repository の抽象・実装の個別メソッド (例: パスワードバリデータ)
- `OrderStatus.fromString` などの純粋 enum 変換
- 金額計算 (税率 10% を含めた subtotal / tax / total)
- 認証エラーの例外 → ユーザー向け文言マッピング

### 3.2 Widget Test

- 1 画面の 4 状態 (Loading / Success / Empty / Error) のうち**実際に存在する状態**
- フォームバリデーションのエラーメッセージ表示
- カテゴリ chip 切替・検索結果 0 件などの UI 挙動

**しないこと**: 画面間遷移を跨いだ検証、Timer / 実 HTTP 通信、Navigator の真の遷移。

### 3.3 Integration Test (本 PoC の中心)

- 複数画面を跨ぐ業務フロー (ログイン → ホーム → 詳細 → カート → 注文完了)
- `ProviderScope.overrides` で Repository だけを Fake 化し、ViewModel / Router / Widget は本番コードを通す
- `Future.microtask` / `ref.listen` 由来の非同期状態遷移が正しく収束するかの検証

**しないこと**: 実 API 疎通、本物の SecureStorage / SharedPreferences、プラットフォームキーボード。

### 3.4 Maestro Smoke

- **真の Black-box**: Simulator の OS キーボード / 遷移アニメ / Accessibility Tree 経由のタップ
- アプリ起動 → オンボーディング → 登録 → 1 商品購入の **happy_path** のみを維持
- タグ付け (`smoke` / `critical`) で CI の Smoke 枠と Regression 枠を分ける (Phase 10)

**しないこと**: バリデーションエラーの網羅、価格計算の網羅、全パス探索。これは integration_test 側に委ねる。

### 3.5 API / System Integration

- 既存の `scripts/smoke.sh` / `scripts/scenario_test.sh` / `.github/workflows/qa-automation.yml` が担う。本 PoC では変更しない。

## 4. Maestro を残す理由

Maestro は "iOS / Android 実機 の Accessibility Tree と実キーボード入力を経由した現実の UX" を検証できる唯一の層。削除すると以下が検知できなくなる:

- 本番ビルドでのオンボーディング PageView の崩れ
- OS バージョン固有のキーボード挙動
- 真の GoRouter / OS 戻るジェスチャの組み合わせ

ただし 16 flow をフル実行するコストは割に合わないので、Phase 10 で happy_path 中心に縮退する。

## 5. Patrol について

[Patrol](https://patrol.leancode.co/) は integration_test を拡張し、OS ダイアログ (permission, biometric) と Native Automator を扱える。将来的な候補として調査に留め、本 PoC では導入しない。

Patrol を検討すべき条件:

- 本物の Push Notification / 位置情報 / カメラ権限ダイアログを含むテストが必要になったとき
- integration_test だけでは Deep Link / URL scheme 由来の遷移を再現できなくなったとき
- iOS / Android 両方で同一シナリオを CI 回す運用が安定してから

## 6. 本戦略で達成を目指すもの

| 指標 | 目標 | 評価方法 |
|---|---|---|
| Fast Feedback CI (Unit + Widget) | 5 分以内 | GitHub Actions mobile.yml の wall-clock |
| Integration Smoke CI | 10 分以内 | mobile-integration.yml (Phase 11) |
| Regression CI | 30 分以内 | mobile-regression.yml (Phase 11) |
| integration_test の初回成功率 | 99% 以上 | ベンチ (Phase 12、未実測) |
| テスト間の状態依存 | 0 件 | Fixture は毎回 new、シングルトン共有無し |
| 無条件リトライ / 固定時間待機 | 0 件 | `tester_extension.dart` の status-based wait helper のみ使用 |
| 本番 Widget への影響 | 最小限 | ValueKey 追加 11 箇所のみ (詳細は `migration_report.md`) |
