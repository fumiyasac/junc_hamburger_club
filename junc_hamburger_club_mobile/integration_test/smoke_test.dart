import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'fixtures/auth_fixture.dart';
import 'fixtures/burger_fixture.dart';
import 'helpers/test_app.dart';
import 'helpers/test_environment.dart';
import 'robots/auth_robot.dart';
import 'robots/burger_detail_robot.dart';
import 'robots/cart_robot.dart';
import 'robots/home_robot.dart';
import 'robots/order_robot.dart';

/// PoC Integration Smoke Test (IT-001 / IT-002 / IT-003)。
///
/// - 各テストは `TestEnvironment.forScenario(...)` で独立した Fake を組む
///   (= シングルトン共有なし)。
/// - 画面操作は Robot 経由、非同期待機は `tester_extension.dart` の状態ベース
///   helper (`waitForText` / `tapWhenReady`) を使い、`pumpAndSettle` は使わない。
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // ─── IT-001: 既存ユーザーのログイン ────────────────────────────────────
  testWidgets(
    'IT-001 既存ユーザーが登録済みメール/パスワードでログインしホームへ遷移する',
    (tester) async {
      final env = TestEnvironment.forScenario(TestScenario.registeredUser);
      await tester.pumpWidget(createTestApp(env));

      final auth = AuthRobot(tester);
      final home = HomeRobot(tester);

      // register モード → login モードへ切り替え
      await auth.switchToLogin();

      // 登録済みユーザーの email / password を入力
      await auth.enterEmail(AuthFixture.registeredUser.email);
      await auth.enterPassword(AuthFixture.validPassword);
      await auth.submit();

      // ホーム画面 (BurgerCard grid 描画) に遷移するまで待つ
      await home.verifyHomeDisplayed();

      // 呼び出し回数の整合: login が 1 回、register は 0 回
      expect(env.userRepository.loginCalled, 1);
      expect(env.userRepository.registerCalled, 0);
    },
  );

  // ─── IT-002: カート数量変更・全削除 ──────────────────────────────────
  testWidgets(
    'IT-002 ログイン済みでカート数量を +/- した後、すべて削除で空になる',
    (tester) async {
      final env = TestEnvironment.forScenario(
        TestScenario.authenticatedWithCart,
      );
      await tester.pumpWidget(createTestApp(env));

      final home = HomeRobot(tester);
      final cart = CartRobot(tester);

      // 認証済みで起動するので /home 直行
      await home.verifyHomeDisplayed();
      await home.openCart();

      await cart.verifyCartHeaderDisplayed();
      await cart.verifyItemQuantity(env.seededBurgerId, 1);
      // 初期 cart (¥980 × 1, 税率 10%): subtotal 980 / tax 98 / total 1078
      await cart.verifyTotalPrice(1078);

      // +1 → 2 (¥980 × 2, 税率 10%): subtotal 1960 / tax 196 / total 2156
      await cart.increment(env.seededBurgerId);
      await cart.verifyItemQuantity(env.seededBurgerId, 2);
      await cart.verifyTotalPrice(2156);

      // -1 → 1 (合計も元に戻る)
      await cart.decrement(env.seededBurgerId);
      await cart.verifyItemQuantity(env.seededBurgerId, 1);
      await cart.verifyTotalPrice(1078);

      // 全削除 → `_EmptyCart` widget が body を占有し、submit ボタン非表示
      await cart.clearAll();
      await cart.verifyEmpty();
      await cart.verifySubmitAbsent();
    },
  );

  // ─── IT-003: 商品選択 → カート → 注文完了 ──────────────────────────
  testWidgets(
    'IT-003 ホームから商品を選びカートに追加し注文を確定、完了画面に遷移する',
    (tester) async {
      final env = TestEnvironment.forScenario(TestScenario.authenticated);
      await tester.pumpWidget(createTestApp(env));

      final home = HomeRobot(tester);
      final detail = BurgerDetailRobot(tester);
      final cart = CartRobot(tester);
      final order = OrderRobot(tester);

      // ホーム → 詳細
      await home.verifyHomeDisplayed();
      await home.openBurger(BurgerFixture.classic.id);

      // 詳細 → カート追加 → 戻る (ボトムナビ経由でカートへ)
      await detail.verifyDisplayed(BurgerFixture.classic.name);
      await detail.addToCart();

      // カート遷移 (ボトムナビの "カート" tap)
      await home.openCart();
      await cart.verifyCartHeaderDisplayed();
      await cart.verifyItemQuantity(BurgerFixture.classic.id, 1);

      // 注文確定
      await cart.submitOrder();

      // 注文完了画面に遷移し、「注文番号」ラベル + orderNumber が表示される
      await order.verifyOrderCompleted();

      // 呼び出し回数: createOrder が **1 回** だけ (重複登録検知)
      expect(env.orderRepository.createOrderCalled, 1);

      // FakeOrderRepository が組み立てた orderNumber を取得して照合する
      final stored = await env.orderRepository.getOrderHistory();
      expect(stored, isNotEmpty);
      final orderNumber = stored.first.orderNumber;
      await order.verifyOrderNumberShown(orderNumber);

      // 注文確定後、`_placeOrder` 内の `cartVM.clearCart()` によりカートは空。
      // UI 経由で /cart に戻るのは order complete のアニメ待ちで遅いので、
      // Fake の内部状態を直接検証する (scenario_matrix IT-003 "カート空に戻る")。
      final remainingCart = await env.cartRepository.getCart();
      expect(remainingCart.isEmpty, isTrue,
          reason: '注文完了後はサーバー側でも cart が空になっているはず');
    },
  );
}
