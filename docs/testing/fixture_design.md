# fixture_design.md

## 1. 設計思想

本プロジェクトの integration_test では、"テスト毎にユーザー登録とログインを繰り返す" という Maestro の最大のコスト源を排除することを設計の起点に据えた。

そのため、以下 3 層を**独立に**組み立てる構成を採る:

1. **Fixture** (不変データ): `integration_test/fixtures/`
2. **Fake Repository** (抽象を満たす in-memory 実装): `integration_test/fakes/`
3. **TestEnvironment** (上 2 つをシナリオ別に組む): `integration_test/helpers/test_environment.dart`

## 2. Fixture

- `AuthFixture` — AppUser / password / token
- `BurgerFixture` — Burger / BurgerCategory
- `CartFixture` — Cart (税率 10% で subtotal / tax / total を合成)
- `OrderFixture` — Order (received ステータスを decimal 計算で組み立て)

### 2.1 要件

- **実行順序・実行日時・乱数に依存しない** (日時は `DateTime.utc(2026, 1, 1)` 固定)
- **lib/data/sources/mock_data.dart のシングルトンを touch しない** (本番 Mock との状態混線を避ける)
- `architecture_guideline.md` のドメインモデルと**整合する値**だけ入れる
  - Cart.subtotal / tax / total の関係 (税率 10%)
  - Burger.isPopular と isAvailable の両立
  - OrderItem.subtotal = unitPrice × quantity + オプション分

## 3. Fake Repository

抽象 `UserRepository` / `BurgerRepository` / `CartRepository` / `OrderRepository` / `PickupSlotRepository` / `NewsRepository` を実装した in-memory 版。

### 3.1 設計方針

- **状態をインスタンス内に閉じ込める**。グローバル変数・シングルトン・静的 Map を持たない
- **呼び出し回数を記録**できるようにする (例: `FakeOrderRepository.createOrderCalled` / `FakeUserRepository.loginCalled`)。これにより "注文が 1 回だけ登録された" のような**動的な重複検知**をテストで assert できる
- **例外も本物に近い動作にする**: `register` で既登録メール → 例外、`login` で誤パスワード → 例外。文字列は UI に表示される文言と揃える

### 3.2 やらないこと

- Fake で**税率を変える** / 金額を勝手に水増しする (= 本番仕様との不整合が混入する)
- `UserRepository.deleteAccount` のような副作用のあるメソッドで **AuthStore を直接 clear する** (PoC スコープ外。将来 AuthStore 自体を Fake で差し替える際に設計する)

## 4. Riverpod Provider Override

本 PoC では `ProviderScope.overrides` 経由で以下**だけ**を差し替える:

```dart
ProviderScope(
  overrides: [
    userRepositoryProvider.overrideWithValue(env.userRepository),
    burgerRepositoryProvider.overrideWithValue(env.burgerRepository),
    cartRepositoryProvider.overrideWithValue(env.cartRepository),
    orderRepositoryProvider.overrideWithValue(env.orderRepository),
    pickupSlotRepositoryProvider.overrideWithValue(env.pickupSlotRepository),
    newsRepositoryProvider.overrideWithValue(env.newsRepository),
  ],
  child: _TestAppRoot(env: env),
);
```

### 4.1 ViewModel / Notifier / UseCase / 画面遷移は差し替えない

task doc §10.3 に明記されている通り、"検証対象そのものを Mock 化しない"。

本 PoC では:

- `authViewModelProvider` (Notifier) → 差し替えず、`setLoggedIn()` を test 側から呼ぶだけ
- `cartViewModelProvider` (Notifier) → 差し替えず、Fake Repository から state を組ませる
- `orderViewModelProvider` → 同上
- `routerProvider` → 差し替えず、本物の GoRouter + redirect ロジックを通す

### 4.2 AuthStore / ApiClient / 永続化系について

- `authStoreProvider` / `apiClientProvider` / `searchHistoryServiceProvider` /
  `themeModeServiceProvider` は現在**差し替えていない**。理由:
  - Repository を Fake で差し替えているので、`ApiClient` にリクエストは飛ばない (UserRepository の login/register が例外や成功を直接返すため)
  - `AuthStore` は "Interceptor が TOKEN_INVALID を検知した時だけ使う" 経路なので、Fake Repository が例外を直接投げる構成では触られない

- もし今後 "Interceptor を本物のまま通す" ような integration_test を書く場合は、
  `authStoreProvider.overrideWithValue(FakeAuthStore())` と `apiClientProvider.overrideWithValue(TestApiClient())` を追加する。既存 `test/helpers/fake_auth_store.dart` を再利用可能。

## 5. TestEnvironment (シナリオ)

4 種類のシナリオを提供:

| TestScenario | initialUser | Cart 初期状態 | 用途 |
|---|---|---|---|
| guest | null | 空 | 未ログインフロー (将来) |
| registeredUser | null | 空 | **IT-001**: ログイン画面経由 |
| authenticated | 登録済み | 空 | **IT-003**: 認証済み → 商品購入 |
| authenticatedWithCart | 登録済み | burger-classic-1 × 1 | **IT-002**: カート操作 |

各シナリオは `TestEnvironment.forScenario(...)` で**新しい Fake 群**をまとめて組む。

## 6. 日時・乱数・ネットワーク

- 日時: `DateTime.utc(2026, 1, 1)` に固定。Clock 差し替えは**しない** (本番コードに Clock 抽象が無く、導入は本 PoC の責務外)
- 乱数: Fake 側で乱数を使わない。orderId / cartItemId はカウンタで連番生成
- ネットワーク: Fake Repository が全エンドポイントを横取りするので HTTP は走らない

## 7. 本番側への影響

Fixture / Fake / TestEnvironment は `integration_test/` に閉じており、`lib/` からの import は無い。本番 Widget 側で変更したのは `app_keys.dart` の新設と、ValueKey の**追加のみ** (削除・リネームなし)。
