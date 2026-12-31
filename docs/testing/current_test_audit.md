# current_test_audit.md — Phase 0 現状調査

`feature/integration-test-poc` 着手時点 (base: `feature/integration_test_strategies` @ `fd365049`) の現状調査結果。
後続 Phase の意思決定の根拠として使う。

## 1. 調査サマリー

| 調査対象 | 現状 | 問題点 | 改善案 | 優先度 | 根拠ファイル |
|---|---|---|---|---|---|
| Flutter SDK / pubspec | Dart `>=3.3.0 <4.0.0`, flutter_riverpod `^3.5.0`, go_router `^18.0.0`, flutter_test のみ (integration_test 未導入) | integration_test パッケージが dev_dependencies に無い | Phase 2 で追加 | 高 | `junc_hamburger_club_mobile/pubspec.yaml` |
| main.dart | `SharedPreferences` から `user_data` を復元 → `addPostFrameCallback` 内で `authViewModelProvider.notifier.setLoggedIn()` | `ProviderScope.overrides` が `userRepositoryProvider` のみ (未使用に近い)。`main` 自体を再利用するとテストで secure storage / shared_preferences 本物を触る | テスト用に `JuncApp` を切り出し、`createTestApp(scenario)` から ProviderScope を再構築 | 高 | `lib/main.dart:1-78` |
| USE_MOCK 切替 | `bool.fromEnvironment('USE_MOCK', defaultValue: false)` を `lib/providers/providers.dart:61` で読み、Api/Mock を分岐 | 本番 Widget 側で Mock 判定しているため、テストでは `USE_MOCK` に依存せず override を直接刺す方針が望ましい | integration_test では `--dart-define=USE_MOCK=true` でも動くが、PoC は override で制御 | 中 | `lib/providers/providers.dart:61-94` |
| Routing | `routerProvider` が `GoRouter` を公開。`_RouterNotifier.redirect()` で auth 状態に応じ redirect。sign-out コールバックが `AuthStore.onSignOut` に wire 済み | router は `authViewModelProvider` を listen しているので、auth 状態差し替えで initial route 制御可能 | テスト毎に `ProviderContainer` を破棄すれば router も再生成される | 中 | `lib/core/router/app_router.dart:1-133` |
| 差し替え対象 Provider | `authStoreProvider`, `apiClientProvider`, `burgerRepositoryProvider`, `newsRepositoryProvider`, `cartRepositoryProvider`, `orderRepositoryProvider`, `pickupSlotRepositoryProvider`, `userRepositoryProvider`, `searchHistoryServiceProvider`, `themeModeServiceProvider` | すべて非 autoDispose / .family 無し。差し替えが素直に書ける | PoC では repository 6 本 + `authStoreProvider` を override | 高 | `lib/providers/providers.dart` |
| Repository 3層 | 各 domain に 抽象 + Api + Mock の 3 実装あり (burger / user / cart / order / pickupSlot / news) | Mock 実装は `lib/data/sources/mock_data.dart` のシングルトンに依存 (= テスト間で可変状態が漏れるリスク) | Fake Repository を test fixture 側で新規実装し、Mock はそのまま触らない | 高 | `lib/data/repositories/*.dart` |
| 認証状態 | access token = memory (AuthStore), refresh token = flutter_secure_storage。`main` で SharedPreferences 復元 → `addPostFrameCallback` で `setLoggedIn()` | テストで "logged-in で起動" を再現するには `authStoreProvider` + `authViewModelProvider` を初期化済みで注入する必要あり | Fixture で `AuthStore` を Fake 化し、`authViewModelProvider` は実装を維持 | 高 | `lib/viewmodels/auth_viewmodel.dart`, `lib/data/stores/auth_store.dart` |
| 既存 Semantics.identifier | register_email_field / register_name_field / register_password_field / register_confirm_password_field / detail_qty_inc / detail_qty_dec / cart_item_{id}_qty_inc,dec / home_category_all_chip / order_complete_number 等 | 一部が動的 (register ↔ login 切替で identifier が変わる)、一部に日本語を含む (search_history_チーズ) | ValueKey と Semantics.identifier の役割を分離。既存 Semantics は Maestro 用に維持 | 中 | `lib/presentation/**` |
| ValueKey | lib/ 配下で Widget 向け ValueKey 使用は実質ゼロ | integration_test から Widget を一意に掴む手段が text/type のみ。重複時の誤操作リスク | `lib/core/constants/app_keys.dart` を新設し、PoC で必要な Widget にのみ付与 | 高 | — |
| 既存 test | 28 ファイル。models / repositories / services / viewmodels / router / widgets / contracts / fixtures / helpers 構成。mocktail + http_mock_adapter + fixture JSON (test/fixtures/api/*) | 既に充実しているので重複実装を避ける必要 | PoC では test/ を触らず integration_test/ を独立作成。共通 fixture は後続で統合検討 | 高 | `junc_hamburger_club_mobile/test/**` |
| アニメーション / Timer | `order_complete_screen` に成功アニメの AnimationController、`order_status_screen` に `Timer.periodic(15s)` のポーリング、shimmer loading が重複 | `pumpAndSettle` が無限待機する箇所 | PoC では `completedOrder` の状態を注入して polling / 成功アニメを回避。全体のアニメ無効化はしない | 高 | `lib/presentation/screens/order_complete_screen.dart`, `order_status_screen.dart` |
| Maestro config | `.maestro/config.yaml` で `executionOrder` を強制 (validation → happy → auth → others)。全 flow が `clearState: true` | 実行順固定でデバッグしにくい・CI で 25〜45 分 | integration_test 移行により Maestro は smoke 最小限へ縮退 (Phase 10 で整理) | 中 | `.maestro/config.yaml` |
| Maestro flows | 15 active + 1 _disabled。stable id を使うものと text ベースのものが混在。PageView / scrollUntilVisible / 動的 Semantics が flaky の主因 | PR #187 で全体を Semantics 書き換えしたが iOS Simulator + XCUITest の tree 連携が不安定 | PoC で IT-001/002/003 相当を Flutter 側に移植、Maestro は happy_path を smoke 枠として残す | 高 | `.maestro/flows/**` |
| Maestro subflow | `onboarding_to_register` の PageView スワイプが構造的に不安定、`register_and_login` が 7 flow から呼ばれる重複コスト | ユーザー登録繰り返しが総実行時間の大きな要因 | integration_test では fixture で `authenticated` 状態を直接構築し repeat を排除 | 高 | `.maestro/subflows/*.yaml` |
| CI: mobile.yml | ubuntu-latest + Flutter stable + pub cache。`analyze + test --coverage` のみ (~2〜3 分) | integration_test / build / Android emulator 未使用 | Level-1 (Fast Feedback) として維持。本 PoC ではこのワークフローを変更しない | 中 | `.github/workflows/mobile.yml` |
| CI: maestro.yml | `feature/ci-maestro-workflow` にのみ存在、main 未マージ。Flutter / Maestro CLI がバージョン pin 無し。macos-latest で 25〜30 分推定 | バージョン未固定 + 実行時間長 + 既知の flaky | 本 PoC ではワークフロー変更無し (Phase 11 で対応)。`actionlint` 等での検証も後続 | 中 | `.github/workflows/maestro.yml` (別ブランチ) |
| CI: qa-automation.yml | user-api + admin-api + MySQL の API smoke/scenario テスト。Flutter には触れていない | mobile と無関係。本 PoC で変更不要 | — | 低 | `.github/workflows/qa-automation.yml` |
| 既存ドキュメント | `docs/` 配下に app_config_rules / error_codes / flutter_api_model_diffs / flutter_auth_guide / options_rules / pickup_slot_rules / webfront_route_guard。`docs/testing/` は未作成 | integration_test / fixture / robot pattern の設計メモが無い | 本 PoC で `docs/testing/` 配下を新規作成 | 高 | `docs/` |

## 2. 本 PoC の作業スコープ外として確認した事項

- `.maestro/**`, `.github/workflows/**` は今回のセッションでは変更しない (タスク定義 §29 "今回のセッションにおける実装範囲")。
- 既存 `test/` を移動したり、既存 Unit/Widget テストを削除・改修する作業は行わない。
- バックエンド / webfront の仕様変更は行わない (CLAUDE.md の `docker-compose.yml` 変更禁止ルールも含む)。
- Patrol の導入は行わない (将来候補として test_strategy.md に記載)。

## 3. integration_test 移行時のリスク / 未検証事項

1. `OrderCompleteScreen` のアニメーションと `OrderStatusScreen` の `Timer.periodic` を回避するため、`orderRepositoryProvider` の Fake が返す初期状態を PoC 内で「ポーリング不要」まで進めた状態にする必要がある。全アニメ無効化はしない。
2. `ProviderScope.overrides` を使うので、`main.dart` の "SharedPreferences からの復元 → `addPostFrameCallback` で `setLoggedIn`" ルートはテスト側で**実行しない**。テスト用 root widget を独立に組み立てる。
3. `routerProvider` は auth 状態 listen なので、`authenticated` fixture を使う場合は "注入直後に initial route = `/home` へ落ちるか" を各テスト冒頭で検証する。
4. `mock_data.dart` のシングルトン可変状態がテスト間で漏れないよう、Fake Repository は PoC 内で独立に閉じる (= `MockData` を直接触らない)。
5. iOS Simulator / Android Emulator の実機実行は本 PoC の責務外。今回は `flutter test integration_test/...` を device 上で実行できる "構造" までを作る。CI 編成 (Phase 11) は後続 PR。

## 4. 次アクション

- Phase 1: `docs/testing/test_scenario_matrix.md` に 16 flow × (移行先, Scenario ID, Assertion) のトレーサビリティを書く。
- Phase 2: `pubspec.yaml` に `integration_test` を追加。
- Phase 3〜7: Fixture / AppKeys / Robot / 非同期 Helper / PoC 3 本。
