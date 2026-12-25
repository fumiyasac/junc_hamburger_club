# CLAUDE.md — Flutter モバイルアプリ

Flutter 3.x / Riverpod 3.x / MVVM / GoRouter 14.x。詳細な設計解説は [`../architecture_guideline.md`](../architecture_guideline.md) §2, §3, §10 に全て書かれているので、本ファイルは実装者が踏みやすい地雷の回避に集中する。

## 絶対に使わないもの

| 禁止 | 代わりに使うもの |
|---|---|
| `freezed` | 手書き `copyWith` を持つ通常クラス |
| `@riverpod` / `build_runner` によるコード生成 | `NotifierProvider` / `AsyncNotifierProvider` を手動定義 |
| `StateNotifier` | `Notifier` / `AsyncNotifier` (Riverpod 3.x) |
| `state.valueOrNull` | `state.value` (`valueOrNull` は 3.x で削除) |
| `build()` 内での `AsyncValue.guard(() => build())` | `build()` は直接 await を書き、`guard()` は `refresh()` 等の別メソッドでのみ使う |

## ディレクトリ対応 (MVVM)

```
lib/
├── presentation/   # View (Widget) — screens/ widgets/
├── viewmodels/     # ViewModel — *_viewmodel.dart
├── data/
│   ├── models/         # データクラス + copyWith
│   ├── repositories/   # インターフェース + Impl
│   └── sources/        # mock_data.dart (現状の実データ源)
├── providers/      # Riverpod Provider 定義 (providers.dart に集約)
└── core/           # constants / router / services / theme
```

**現状**: Repository 実装は `data/sources/mock_data.dart` を返す。Dio は `pubspec.yaml` に入っているが未配線。実 API 呼び出しに切り替える場合は Repository Impl 側の差し替えで完結させ、ViewModel には触らないこと。

## Provider の使い分け

| 用途 | Provider |
|---|---|
| 同期的な状態 (カート・認証・検索クエリ) | `NotifierProvider<VM, State>` |
| 非同期データ (API 風データ取得) | `AsyncNotifierProvider<VM, State>` |
| 読み取り専用の単一インスタンス (Repository) | `Provider` |

## 常用コマンド

```bash
flutter pub get
flutter doctor -v
flutter devices

# iOS シミュレータ (localhost で user-api に直通)
flutter run -d "iPhone 17 Pro Max" --dart-define=API_HOST=localhost

# Android エミュレータ (10.0.2.2 がホストマシン)
flutter run -d emulator-5556 --dart-define=API_HOST=10.0.2.2
```

`API_HOST` は `lib/core/constants/api_constants.dart` で `String.fromEnvironment` 経由で解決される。デフォルトは `10.0.2.2`。

## その他の注意

- UI は Material 3 + Google Fonts (Nunito)。カラーは `core/theme/` の `AppColors` を使い、ハードコードしない
- ルーティングは `core/router/` の GoRouter + ShellRoute。ボトムナビは ShellRoute が担当するので、各画面側に BottomNavigationBar を持たせない
- トラブルシューティングは [`../README.md`](../README.md) §13 を参照

## テスト (Unit / Widget / 契約)

- `flutter test` で全層通る前提 (model / contract / repository / viewmodel / widget)
- 契約テスト (`test/contracts/<endpoint>_contract_test.dart`) は fixture の必須キー存在を assert する層。model が未読の新規フィールド (例: `Order.pickupAt`, `OrderItem.options`) も fixture レベルで先行監視し、backend 側で rename された場合に `test/models/*` より先に落ちる位置づけ
- `flutter test --coverage` で `coverage/lcov.info` を生成 (CI は artifact にアップロード)
- フィクスチャは `test/fixtures/api/*.json` に配置 (`scripts/record-fixtures.sh` で再生成)
- テストヘルパ:
  - `test/helpers/fixtures.dart` — `loadFixture(path)` / `loadFixtureData(path)`
  - `test/helpers/test_dio.dart` — `(Dio, DioAdapter) = buildTestDio()`
- AsyncValue の error 遷移を待つときは `try/catch` ではなく `container.listen(provider, (prev, next) { if (next.hasError) completer.complete(next); }, fireImmediately: true)` + `Completer.future.timeout(...)`。build() 中の例外は `AsyncError` に包まれるため、`throwsA` は捕まえられない
- BurgerCard など高さを持つ Widget は `SizedBox(width: ..., height: ...)` で囲んでから `pumpWidget` しないとオーバーフローで `takeException()` が exception を返す
- 新機能を実装する AI は **最低限 model テスト (fixture ベース) + VM の 3 状態テスト** を追加する。詳細は `.claude/skills/flutter-feature/SKILL.md` の「テスト (必須)」節参照

### バックエンド変更の検知

`.github/workflows/mobile-fixture-sync.yml` が backend 変更 PR で自動実行し、`scripts/record-fixtures.sh` 再生成 → `git diff --exit-code` でフィクスチャ drift を検知する。落ちた場合は `.claude/skills/api-fixture-sync/SKILL.md` の手順で再生成してコミット。

## E2E テスト (Maestro)

`.maestro/` 配下に Maestro フローを配置している (リポジトリルート直下)。現在のフロー:

- `happy_path` — オンボーディング → 新規登録 → バーガー詳細 → カート追加 → 注文確定 → 注文完了
- `invalid_email` — @ を含まないメールでバリデーションエラー
- `short_password` — 7 文字パスワードでバリデーションエラー
- `pickup_and_order` — ピックアップ時刻 (12:00) を選んで注文確定、完了画面に反映されることを確認 (#124 / #148 対応)
- `options_and_order` — バーガー詳細でパティ (ダブル+600) + チェダー (+150) を選択、売切項目 (アボカド) が選べないこと、カートに「ダブル / チェダーチーズ」で表示、合計 ¥1573 で注文確定まで通る
- `mypage_and_signout` — 登録 → 注文 → マイページ (プロフィール + 履歴) → プロフィール編集 → ヘルプ → ログアウト
- `existing_user_login` — 登録 → ログアウト → ログインモードに切替 → 同じメール/パスワードで再ログイン (Issue #31 P1)
- `search_flow` — 検索タブで「チーズ」入力 → debounce 後に「ダブルチーズバーガー」ヒット → 空クエリで履歴 chip 復元 (Issue #31 P1)
- `duplicate_registration` — 同一セッション内で同じメールで再登録を試みて「このメールアドレスは既に登録されています」エラーを確認 (Issue #31 P1 エラー系)
- `wrong_password_login` — 正しいメール + 誤ったパスワードで login → 「メールアドレスまたはパスワードが正しくありません」エラーを確認 (Issue #31 P1 エラー系)
- `password_mismatch` — 新規登録で password と confirm_password が食い違う場合に「パスワードが一致しません」バリデーションが出ることを確認 (Issue #31 P1 バリデーション)
- `category_filter` — ホームのカテゴリ chip (すべて / グルメ / チキン / ベジタリアン) を切り替えて grid のバーガーが絞り込まれることを確認 (Issue #31 P2)
- `cart_quantity_and_clear` — カート各アイテムの +/- タップで数量が変動、1→0 で自動削除、「すべて削除」確認ダイアログで空カートに戻ることを確認 (Issue #31 P1)
- `burger_detail_display` — バーガー詳細 (JUNCクラシックバーガー) でタグ・レーティング・カロリー・材料リストが mock_data と同じ値で表示されることを確認 (Issue #31 P2)
- `active_order_banner` — 注文確定前はバナー非表示、注文後にホームへ戻ると「オーダー中 <orderNumber>」バナーが出てタップで注文状況画面へ遷移することを確認 (Issue #31 P2)
- `popular_badge` — 詳細画面で人気商品 (JUNCクラシック) にのみ「人気」タグが出て、非人気商品 (ベーコン) には出ないことを確認 (Issue #31 P2)

**重要**: 現在 Repository は全てモック実装 (詳細は上部 "現状" 節)。したがって Maestro テストは **モック駆動のアプリに対して動作** する。バックエンド起動は不要。実 API 接続に切り替えた際はフロー側に認証 API のレート/重複対策が必要。

### セットアップ

```bash
# Maestro CLI (初回のみ)
curl -Ls "https://get.maestro.mobile.dev" | bash
export PATH="$PATH":"$HOME/.maestro/bin"

# iOS シミュレータを起動 & アプリを (debug で) インストール
open -a Simulator
flutter run -d "iPhone 17 Pro Max" --dart-define=API_HOST=localhost
# アプリが立ち上がったら一度停止 (q)。シミュレータにアプリは残る。
```

### 実行

```bash
# リポジトリルートから。1 本ずつ実行する場合:
maestro test .maestro/flows/happy_path.yaml
maestro test .maestro/flows/invalid_email.yaml
maestro test .maestro/flows/short_password.yaml
maestro test .maestro/flows/pickup_and_order.yaml
maestro test .maestro/flows/options_and_order.yaml
maestro test .maestro/flows/mypage_and_signout.yaml
maestro test .maestro/flows/existing_user_login.yaml
maestro test .maestro/flows/search_flow.yaml
maestro test .maestro/flows/duplicate_registration.yaml
maestro test .maestro/flows/wrong_password_login.yaml
maestro test .maestro/flows/password_mismatch.yaml
maestro test .maestro/flows/category_filter.yaml
maestro test .maestro/flows/cart_quantity_and_clear.yaml
maestro test .maestro/flows/burger_detail_display.yaml
maestro test .maestro/flows/active_order_banner.yaml
maestro test .maestro/flows/popular_badge.yaml

# 全フロー (config.yaml の executionOrder に従う):
maestro test .maestro/flows
```

各フローは先頭で `launchApp: clearState: true` を実行するため、前のフローの状態は引き継がない。

### CI 実行

`.github/workflows/maestro.yml` が `junc_hamburger_club_mobile/**` / `.maestro/**` 変更時の PR で自動実行する (macos-latest / iOS シミュレータ)。失敗時は `~/.maestro/tests/**` が `maestro-artifacts` として 7 日間保管される (Run → Artifacts からダウンロード可)。手動実行は Actions タブの `maestro` → `Run workflow` から。

### フローから要素を特定する方針

- **重要 (CI の iOS 26 シミュレータ)**: Flutter の生 `Text` ウィジェットは `SemanticsBinding.ensureSemantics()` を呼んでも XCUITest の a11y ツリーに公開されない。visible / tap の判定対象は **ボタンテキスト (ElevatedButton 系)** か **`Semantics(identifier: ...)` 付きの要素** に限定する。plain Text を assert するとローカルでは通っても CI では落ちる
- 現状の Semantics identifier 一覧:
  - オンボーディング: `onboarding_page_1_next` / `onboarding_page_2_next` / `onboarding_start` (ページごとに unique id にして PageView animation 完了を subflow で明示的に待てるようにしている)
  - 登録 / ログインフォーム: `register_name_field` / `register_email_field` / `register_password_field` / `register_confirm_password_field` / `register_submit_button` / `login_submit_button`
  - ホーム: `home_search_bar` / `home_category_all_chip` / `home_category_<id>_chip` / `home_popular_section` / `active_order_banner`
  - BurgerCard (縦横共通): `burger_card_<burgerId>` (label=burger.name)
  - バーガー詳細: `detail_burger_name` / `detail_qty_inc` / `detail_qty_dec`
  - カート: `cart_title` / `cart_empty_message` / `cart_item_<burgerId>_qty_inc` / `cart_item_<burgerId>_qty_dec` / `cart_clear_confirm_button`
  - ピックアップ時刻 chip: `pickup_slot_HH:mm`
  - 注文完了: `order_complete_title`
  - 注文状況: `order_status_title`
  - マイページ: `mypage_title` / `signout_confirm_button` / `order_history_card_<id>`
  - 検索: `search_input` / `search_history_<q>` / `search_suggestion_<tag>`
  - 下部ナビ: `bottom_nav_ホーム` / `bottom_nav_検索` / `bottom_nav_カート` / `bottom_nav_マイページ`
  - テーマ: `theme_mode_<label>`
- 固定 `sleep` を書かず、`extendedWaitUntil: visible: ...` で状態を待つ
- テストデータは `evalScript: ${output.email = 'e2e-' + Date.now() + '@example.com'}` で実行毎にユニーク化する (モック Repository の重複登録エラー回避)
