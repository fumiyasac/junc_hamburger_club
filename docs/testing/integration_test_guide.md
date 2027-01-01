# integration_test_guide.md

本 PoC で導入した `junc_hamburger_club_mobile/integration_test/` の実行方法と、新規テスト追加手順。

## 1. 必要環境

- Flutter 3.50.0 (fvm 利用、`junc_hamburger_club_mobile/.fvmrc` 準拠)
- iOS Simulator (Xcode 必要) または Android Emulator (SDK + AVD)
- `pubspec.yaml` の dev_dependencies に `integration_test` (本 PoC で追加済み)

## 2. 初期セットアップ

```bash
cd junc_hamburger_club_mobile
flutter pub get
flutter devices  # 使うデバイス ID を確認
```

主要デバイス ID の例:

- iOS Simulator: `"iPhone 17 Pro Max"` など動いているシミュレータ名
- Android Emulator: `emulator-5554` / `emulator-5556`

## 3. テスト実行

### 3.1 ローカルで PoC 3 本を回す

```bash
# iOS Simulator
flutter test integration_test/smoke_test.dart -d "iPhone 17 Pro Max"

# Android Emulator
flutter test integration_test/smoke_test.dart -d emulator-5556
```

### 3.2 USE_MOCK dart-define について

本 PoC では `ProviderScope.overrides` で Repository を**直接**差し替えるため、
`--dart-define=USE_MOCK=true` は**不要**。混乱回避のため指定しないこと。

もし `--dart-define=USE_MOCK=true` を付けた場合、Repository の一次選択は Mock 実装
(`lib/data/repositories/*_mock_repository.dart`) になるが、その後 `overrides` が
再び Fake 実装に差し替える。結果は同じだが、依存ライフサイクルが読みづらくなる。

## 4. ディレクトリ構成

```
junc_hamburger_club_mobile/integration_test/
├── smoke_test.dart              # エントリーポイント (PoC 3 本)
├── fixtures/                     # 固定テストデータ
│   ├── auth_fixture.dart        # AppUser / password
│   ├── burger_fixture.dart      # Burger / BurgerCategory
│   ├── cart_fixture.dart        # Cart (税率 10% で合成)
│   └── order_fixture.dart       # Order (received)
├── fakes/
│   └── fake_repositories.dart   # UserRepository / CartRepository 他の Fake 実装
├── helpers/
│   ├── test_environment.dart    # TestScenario 列挙 + Fake インスタンス
│   ├── test_app.dart            # createTestApp(env) — ProviderScope + MaterialApp.router
│   └── tester_extension.dart    # 状態ベース wait 系の WidgetTester extension
└── robots/
    ├── common.dart              # findBySemanticsIdentifier()
    ├── auth_robot.dart
    ├── home_robot.dart
    ├── burger_detail_robot.dart
    ├── cart_robot.dart
    └── order_robot.dart
```

## 5. 新規 integration_test を追加する手順

### 5.1 シナリオを定義する

1. `test_scenario_matrix.md` に新しい Scenario ID (IT-00X) を追記
2. 既存 TestScenario (`guest` / `registeredUser` / `authenticated` / `authenticatedWithCart`) で足りるか確認
3. 足りない場合は `helpers/test_environment.dart` の enum に追加し、初期状態を `forScenario` に加える

### 5.2 Fixture / Fake が不足していれば足す

- 新しいドメインデータは `fixtures/*_fixture.dart` に**不変な static 値**として追加
- 新しい Repository メソッドが Fake で未実装なら `fakes/fake_repositories.dart` の該当 Fake に追加
- 既存 Mock (`lib/data/repositories/*_mock_repository.dart`) は**触らない** (本番 Mock 挙動を壊さないため)

### 5.3 Robot に足りない操作を追加

- 1 画面 = 1 Robot の原則。別画面の操作を既存 Robot に混ぜない
- 操作メソッドは `tester_extension.dart` の `tapWhenReady` / `waitForText` を経由する
- `pumpAndSettle` は書かない (理由は `flaky_test_prevention.md` を参照)

### 5.4 テスト本体を書く

```dart
testWidgets('IT-00X シナリオ説明', (tester) async {
  final env = TestEnvironment.forScenario(TestScenario.authenticated);
  await tester.pumpWidget(createTestApp(env));

  final home = HomeRobot(tester);
  // ... 操作と検証
  expect(env.orderRepository.createOrderCalled, 1);
});
```

## 6. トラブルシューティング

### 6.1 `/home` に遷移しない

`TestScenario.authenticated` や `authenticatedWithCart` では、`_TestAppRoot` が
post-frame で `setLoggedIn()` を呼ぶ。`verifyHomeDisplayed()` のタイムアウトが
伸びる場合は初期状態と redirect ロジック (`app_router.dart:34-41`) の整合を確認。

### 6.2 カートの初期件数が 0 のまま

`CartViewModel.build()` は **ログイン状態のときに** `Future.microtask(loadCart)` を
スケジュールする。`authenticatedWithCart` では `ref.listen` 側 (false → true 遷移)
で loadCart が呼ばれる。これが pump で 1 フレーム進むのを `tapWhenReady` が
待つので、通常は意識しなくてよい。待たされる場合は `TesterExtension` 側の
`pumpAndTick` の interval を見直す。

### 6.3 OrderCompleteScreen で pumpAndSettle が止まらない

`_SuccessAnimation` の `AnimationController` が繰り返しアニメを持っているため
`pumpAndSettle` は無限待機になる。本 PoC では使っていない。もし新しいテストで
利用したくなった場合は `waitForWidget(find.byKey(AppKeys.orderCompleteScreen))` で
到達確認する方針に揃える。

### 6.4 ディスク容量不足で `flutter` が失敗する

本 PoC 作成時に `/` の空き容量が 127Mi となり、`flutter analyze` / `flutter test`
が内部で engine 再キャッシュを試みて失敗した事例あり。以下で復旧:

```bash
flutter clean
rm -rf ~/.pub-cache/_temp
# iOS Simulator デバイスデータ掃除 (必要なら):
xcrun simctl delete unavailable
```

## 7. 既存 `test/` との棲み分け

- 既存 `test/` (Unit / Widget / contracts / fixtures JSON) は**そのまま維持**
- 共通利用できる `test/fixtures/api/*.json` は integration_test から直接読まない。
  読みたい場合は `integration_test/fixtures/` 側に再定義し、JSON は後続フェーズで統合検討
- 既存の `test/helpers/fake_auth_store.dart` は integration_test/fakes/ とは別物。
  一方は `AuthStore` のメモリ版、もう一方は Repository の Fake。重複せず共存
