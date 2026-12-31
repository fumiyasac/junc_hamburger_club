# robot_pattern.md

## 1. 採用理由

テストシナリオと画面操作の詳細を分離し、

- **シナリオコードが "何をするテストか" に集中できる**
- **画面側のウィジェット変更に追従するコストが Robot ファイル 1 枚で済む**
- 新しいテストで同じ操作をコピペ実装せずに済む

を実現する。

## 2. Robot の責務境界

| Robot | 担当画面 | 典型的な操作 |
|---|---|---|
| `AuthRobot` | `RegisterScreen` (/register) | register ↔ login モード切替、email/password 入力、submit、エラー文言確認 |
| `HomeRobot` | `HomeScreen` (/home) + MainShell bottomNav | 画面到達検知、BurgerCard tap、ボトムナビ遷移 |
| `BurgerDetailRobot` | `BurgerDetailScreen` (/burger/:id) | 商品名確認、カート追加 |
| `CartRobot` | `CartScreen` (/cart) | ヘッダ / 空表示 / 数量確認、+/- / clearAll / submitOrder |
| `OrderRobot` | `OrderCompleteScreen` (/order-complete/:id) | 注文完了確認、orderNumber 表示確認 |

## 3. やらないこと

- **Robot から Repository を直接変更しない** — Fake の状態はテスト本体 (またはシナリオ) から触る
- **Robot から Provider の state を書き換えない** — `setLoggedIn()` 等も `TestEnvironment` と `_TestAppRoot` に任せる
- **業務フロー全体を Robot に詰め込まない** — "ログイン → 商品購入 → 注文完了" は複数 Robot を組み合わせたテスト本体で記述する
- **Robot 間の継承は作らない** — 共通操作は `tester_extension.dart` の `WidgetTesterWaitExtension` にまとめる

## 4. 画面操作の優先順位

task doc §11 に従う:

1. `find.byKey()` — 第一選択 (本 PoC の AppKeys で定義)
2. `find.byType()` — 唯一性が担保できる場合
3. `find.descendant()` / `find.ancestor()` — 親子関係で絞り込む
4. `find.text()` — 文言が仕様として確定しているとき
5. `find.bySemanticsLabel()` / `common.dart` の `findBySemanticsIdentifier()` — Maestro 用 Semantics と共用するとき

## 5. 新規 Robot 追加手順

1. `integration_test/robots/<screen>_robot.dart` を新規作成
2. 入力: `WidgetTester tester` を受けるコンストラクタ
3. 公開 API は **動詞** (verifyXxx / openXxx / submitXxx)、副作用のない verify 系と副作用のある操作系を**別メソッドにする**
4. 内部で `tapWhenReady` / `waitForWidget` / `waitForText` を使う。`pumpAndSettle` は使わない
5. 追加した Robot を `smoke_test.dart` / `regression_test.dart` から import する

## 6. Assertion の配置方針

- **画面上の表示に関する Assertion は Robot に置く** (`verifyCartHeaderDisplayed`、`verifyOrderNumberShown` 等)
- **呼び出し回数 / Fake の内部状態に関する Assertion はテスト本体に置く** (`expect(env.orderRepository.createOrderCalled, 1)` 等)

この分担により、UI が多少変わっても Robot を直せば良く、Fake のインターフェースが変わればテスト本体を直せば良いという、変更の影響範囲を切り分けやすくなる。

## 7. ベストプラクティス例

```dart
// ❌ 悪い: 画面挙動と業務ロジックが混ざり、再利用もできない
testWidgets('...', (tester) async {
  await tester.enterText(find.byType(TextFormField).at(1), 'test@example.com');
  await tester.tap(find.text('ログイン'));
  await tester.pumpAndSettle(); // ← 要 pumpAndSettle 禁止
  expect(find.text('ホーム'), findsOneWidget);
});

// ✅ 良い: Robot に委譲、状態ベースで待つ
testWidgets('...', (tester) async {
  await tester.pumpWidget(createTestApp(env));
  final auth = AuthRobot(tester);
  final home = HomeRobot(tester);

  await auth.switchToLogin();
  await auth.enterEmail('test@example.com');
  await auth.enterPassword('secret');
  await auth.submit();
  await home.verifyHomeDisplayed();
});
```
