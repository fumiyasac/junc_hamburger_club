# flaky_test_prevention.md

## 1. 原則

本 PoC では以下を**禁止**する:

- `Future.delayed(const Duration(seconds: N))` 的な固定時間待機
- `tester.pumpAndSettle()` の無条件使用
- 失敗テストを隠すための無条件リトライ

代わりに、**条件成立で速やかに終了**する状態ベース helper を `integration_test/helpers/tester_extension.dart` に用意した。

## 2. pumpAndSettle を使わない理由

本プロジェクトには `pumpAndSettle` が**終わらない要因**が複数ある:

| 発生源 | 挙動 | 場所 |
|---|---|---|
| `AnimationController.repeat()` 相当のループ | 成功チェックのバウンス表現 | `lib/presentation/screens/cart/order_complete_screen.dart` の `_SuccessAnimation` |
| `Timer.periodic(15s)` | 注文ステータスの Polling | `lib/presentation/screens/orders/order_status_screen.dart` |
| Shimmer | 画像読み込み中の無限グラデーション | `lib/presentation/widgets/shimmer_loading.dart` / `BurgerImage` |
| Stream.periodic | 一部の通知監視 | `lib/core/services/order_status_notifier.dart` 等 |

これらが生きている間は `pumpAndSettle` のデフォルト 10 秒タイムアウトで必ず例外になる。

## 3. 代わりに使う Wait Helper

`tester_extension.dart` に以下の WidgetTester extension を定義:

| Helper | 用途 | タイムアウト既定 |
|---|---|---|
| `waitForWidget(finder)` | finder が 1 件以上あるまで待つ | 5s |
| `waitForAbsent(finder)` | finder が 0 件になるまで待つ | 5s |
| `waitForText(text)` | テキスト描画まで待つ | 5s |
| `tapWhenReady(finder)` | 存在 + hitTestable を確認してから tap | 5s |

**いずれもタイムアウト時は Finder と理由を含む `TestFailure` を投げる**。無限ループは作らない。

### 3.1 内部実装の要点

- `while (DateTime.now().isBefore(deadline))` のループで `tester.pump(100ms)` を回しつつ条件を再評価
- `hitTestable` で `AbsorbPointer` / `IgnorePointer` / 非表示をはじく
- `pump` しか呼ばないため、`AnimationController.repeat` 等の無限アニメは**進めるだけ** (完了は待たない)

## 4. 画面遷移の待ち方

```dart
// 遷移元の tap
await tester.tapWhenReady(find.byKey(AppKeys.cartSubmitOrderButton));

// 遷移先の画面固有 Widget を待つ (pumpAndSettle は使わない)
await tester.waitForWidget(
  find.byKey(AppKeys.orderCompleteScreen),
  timeout: const Duration(seconds: 8),
);
```

## 5. キーボード・スクロールの扱い

本 PoC では以下の制約下で**キーボード操作を発動しない**:

- `AuthRobot.enterEmail/enterPassword` は `tester.enterText()` を使う。この API は実キーボードを立ち上げず内部で value を設定する
- CartScreen 等でのスクロール操作は PoC では不要 (画面に収まる情報のみを検証)

将来的にキーボードが絡むケース (search bar 等) を追加する際は、`FocusNode.unfocus()` を発火させる helper を追加して検討する。

## 6. アニメーションの扱い

task doc §13.4 に従い、**本番アニメーションは維持する**:

- 全アニメ無効化 (`disableAnimationsTestMode = true`) は**しない**
- Maestro smoke には "本物のアニメを通した" happy_path を残す
- integration_test で特定画面のみアニメ Duration を 0 にする必要が出たら、ViewModel / screen にテスト経路を追加するのではなく、Fake Repository の初期状態で "アニメを発火しない状態" を作れないか検討する

本 PoC の `OrderCompleteScreen` では、`_SuccessAnimation` の繰り返しアニメを**止めない**まま、画面到達と orderNumber 表示だけで検証を完結させている。

## 7. 失敗時の調査フロー (Flaky Test Investigation)

```mermaid
flowchart TD
  F[テスト失敗] --> T1{タイムアウト?}
  T1 -- yes --> T2{wait helper の finder は正しい?}
  T2 -- no --> F1[finder を修正]
  T2 -- yes --> T3{本番 Widget が state を更新していない?}
  T3 -- yes --> R1[Repository Fake が await 完了していない / state が流れていない]
  T3 -- no --> T4{AnimationController / Timer 由来?}
  T4 -- yes --> R2[tapWhenReady + waitFor... に限定し pumpAndSettle を剥がす]
  T1 -- no --> T5{assertion 失敗?}
  T5 -- yes --> R3[Fixture / Fake の初期状態と期待値の整合を見直す]
```

## 8. リトライの扱い

- GitHub Actions 側のステップレベル `continue-on-error` は使わない
- テスト本体に `retry: N` 相当は書かない
- Flaky と判明したテストは**一時 skip** するより、まず原因特定 (`flaky_test_prevention.md` §7 のフロー) に入る

task doc §22 にある通り、短期間の少ない試行回数で "安定" を主張しない。ベンチ (Phase 12) で 20〜30 回回した結果を根拠とする。
