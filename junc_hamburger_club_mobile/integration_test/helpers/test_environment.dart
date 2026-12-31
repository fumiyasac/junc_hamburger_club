import 'package:junc_hamburger_club/data/models/cart.dart';
import 'package:junc_hamburger_club/data/models/order.dart';
import 'package:junc_hamburger_club/data/models/user.dart';

import '../fakes/fake_repositories.dart';
import '../fixtures/auth_fixture.dart';
import '../fixtures/burger_fixture.dart';
import '../fixtures/cart_fixture.dart';
import '../fixtures/order_fixture.dart';
import '../fixtures/pickup_slot_fixture.dart';

/// テスト開始時のシナリオ列挙。
///
/// `architecture_guideline.md` のドメインモデル (User / Burger / Cart / Order /
/// PickupSlot) と整合させており、実装に存在しない状態は入れない。
///
/// - [guest]: 未ログイン。/onboarding から始まる (ただし現状の router は
///   `/home` を initialLocation に持つため、redirect で /onboarding へ飛ぶ)。
/// - [registeredUser]: ユーザーだけ存在、未ログイン。login 画面経由の PoC で使う。
/// - [authenticated]: ログイン済み、カートは空。/home から始まる。
/// - [authenticatedWithCart]: ログイン済み + カートに 1 件の商品。
/// - [authenticatedWithPickupSlots]: ログイン済み + 空カート + pickup slot 群
///   (11:00 / 11:30 満枠 / 12:00 / 12:30) を seed。IT-006 で使用。
/// - [authenticatedWithHistory]: ログイン済み + カートは空 + 過去注文 1 件。
///   IT-007 で mypage の "📋 注文履歴" を描画するために使用。
enum TestScenario {
  guest,
  registeredUser,
  authenticated,
  authenticatedWithCart,
  authenticatedWithPickupSlots,
  authenticatedWithHistory,
}

/// 1 テストあたりの Fake インスタンス群をまとめたコンテナ。
///
/// テスト本体から `env.userRepository.loginCalled` のようにアクセスし、
/// 呼び出し回数を assert するのに使う。
class TestEnvironment {
  final TestScenario scenario;
  final FakeUserRepository userRepository;
  final FakeBurgerRepository burgerRepository;
  final FakeCartRepository cartRepository;
  final FakeOrderRepository orderRepository;
  final FakePickupSlotRepository pickupSlotRepository;
  final FakeNewsRepository newsRepository;

  /// 初期状態でログイン済み扱いとする user。null = 未ログイン。
  final AppUser? initialUser;

  /// post-frame で `router.go(initialLocation)` を実行させたい時に設定する。
  /// null の場合、GoRouter の `initialLocation: '/home'` + redirect logic に従う。
  ///
  /// 例: `registeredUser` シナリオは onboarding をスキップして直接 /register に
  /// 到達させたいので `/register` を指定する。
  final String? initialLocation;

  TestEnvironment._({
    required this.scenario,
    required this.userRepository,
    required this.burgerRepository,
    required this.cartRepository,
    required this.orderRepository,
    required this.pickupSlotRepository,
    required this.newsRepository,
    required this.initialUser,
    required this.initialLocation,
  });

  factory TestEnvironment.forScenario(TestScenario scenario) {
    final userRepo = FakeUserRepository(
      registeredUser: AuthFixture.registeredUser,
      validPassword: AuthFixture.validPassword,
    );
    final burgerRepo = FakeBurgerRepository();
    final newsRepo = FakeNewsRepository();

    late final FakeCartRepository cartRepo;
    late final FakePickupSlotRepository pickupRepo;
    late final FakeOrderRepository orderRepo;
    AppUser? initialUser;
    // registeredUser シナリオは "login 画面経由のログイン" が主眼なので、
    // 未認証 → /onboarding の redirect を飛ばして直接 /register へ着地させる。
    // onboarding の PageView スワイプは integration_test では flaky になりやすい
    // (真の E2E は Maestro happy_path で担保する) ため意図的にスキップする。
    String? initialLocation;

    switch (scenario) {
      case TestScenario.guest:
        cartRepo = FakeCartRepository();
        pickupRepo = FakePickupSlotRepository();
        orderRepo = FakeOrderRepository();
      case TestScenario.registeredUser:
        cartRepo = FakeCartRepository();
        pickupRepo = FakePickupSlotRepository();
        orderRepo = FakeOrderRepository();
        initialLocation = '/register';
      case TestScenario.authenticated:
        cartRepo = FakeCartRepository();
        pickupRepo = FakePickupSlotRepository();
        orderRepo = FakeOrderRepository();
        initialUser = AuthFixture.registeredUser;
      case TestScenario.authenticatedWithCart:
        final Cart initialCart = CartFixture.withBurger(
          cartItemId: 'ci-1',
          quantity: 1,
        );
        cartRepo = FakeCartRepository(initial: initialCart);
        pickupRepo = FakePickupSlotRepository();
        orderRepo = FakeOrderRepository();
        initialUser = AuthFixture.registeredUser;
      case TestScenario.authenticatedWithPickupSlots:
        cartRepo = FakeCartRepository();
        pickupRepo =
            FakePickupSlotRepository(day: PickupSlotFixture.defaultDay);
        orderRepo = FakeOrderRepository();
        initialUser = AuthFixture.registeredUser;
      case TestScenario.authenticatedWithHistory:
        cartRepo = FakeCartRepository();
        pickupRepo = FakePickupSlotRepository();
        final Order past = OrderFixture.received(
          id: 'order-past-1',
          orderNumber: 'JC-0001',
          items: CartFixture.withBurger(cartItemId: 'ci-seed').items,
        );
        orderRepo = FakeOrderRepository(initialHistory: [past]);
        initialUser = AuthFixture.registeredUser;
    }

    return TestEnvironment._(
      scenario: scenario,
      userRepository: userRepo,
      burgerRepository: burgerRepo,
      cartRepository: cartRepo,
      orderRepository: orderRepo,
      pickupSlotRepository: pickupRepo,
      newsRepository: newsRepo,
      initialUser: initialUser,
      initialLocation: initialLocation,
    );
  }

  /// `authenticatedWithCart` シナリオで使う既定バーガー ID。
  String get seededBurgerId => BurgerFixture.classic.id;
}
