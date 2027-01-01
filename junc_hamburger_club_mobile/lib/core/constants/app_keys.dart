import 'package:flutter/foundation.dart';

/// テスト (特に integration_test) から安定して Widget を掴むための ValueKey 集約。
///
/// 方針:
/// - 既存の `Semantics(identifier: ...)` は Maestro 用に維持し、本 Key とは**役割を分ける**。
///   - `Semantics.identifier` = アクセシビリティツリー経由 (Maestro)
///   - `ValueKey` = Flutter の Widget tree 経由 (WidgetTester.find.byKey)
/// - 本クラスで Key を定義するのは **integration_test で頻繁に掴む必要がある**
///   操作対象 (submit ボタン / add-to-cart / clear-cart / order / tab 遷移等) に限定する。
/// - List の index ベース Key は作らず、burgerId 等の安定 ID でパラメタ化する。
abstract final class AppKeys {
  AppKeys._();

  // ─── Auth (RegisterScreen) ───────────────────────────────────────────────
  /// register / login どちらのモードでも**同じ Key** で submit できるようにする。
  /// 既存の `Semantics.identifier` は動的 (`register_submit_button` ↔
  /// `login_submit_button`) で、Maestro の flaky 要因だった経緯あり。
  static const authSubmitButton = ValueKey('auth_submit_button');
  static const authModeToggleButton = ValueKey('auth_mode_toggle_button');

  // ─── Home / Burger Card ──────────────────────────────────────────────────
  static ValueKey<String> burgerCard(String burgerId) =>
      ValueKey('burger_card_$burgerId');

  // ─── BurgerDetailScreen ──────────────────────────────────────────────────
  static const burgerDetailAddToCartButton =
      ValueKey('burger_detail_add_to_cart_button');

  // ─── CartScreen ──────────────────────────────────────────────────────────
  static const cartSubmitOrderButton = ValueKey('cart_submit_order_button');
  static const cartClearAllButton = ValueKey('cart_clear_all_button');
  static const cartClearConfirmButton = ValueKey('cart_clear_confirm_button');
  static ValueKey<String> cartItemIncrement(String burgerId) =>
      ValueKey('cart_item_${burgerId}_inc');
  static ValueKey<String> cartItemDecrement(String burgerId) =>
      ValueKey('cart_item_${burgerId}_dec');

  // ─── OrderCompleteScreen ─────────────────────────────────────────────────
  static const orderCompleteScreen = ValueKey('order_complete_screen');
  static const orderCompleteBackHomeButton =
      ValueKey('order_complete_back_home_button');
  static const orderCompleteCheckStatusButton =
      ValueKey('order_complete_check_status_button');

  // ─── MypageScreen ────────────────────────────────────────────────────────
  static const mypageSignOutButton = ValueKey('mypage_sign_out_button');
  static const mypageSignOutConfirmButton =
      ValueKey('mypage_sign_out_confirm_button');
}
