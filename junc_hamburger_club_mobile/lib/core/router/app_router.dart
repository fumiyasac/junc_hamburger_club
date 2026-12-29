import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../providers/providers.dart';
import '../../viewmodels/auth_viewmodel.dart';
import '../../presentation/screens/onboarding/onboarding_screen.dart';
import '../../presentation/screens/onboarding/password_reset_screen.dart';
import '../../presentation/screens/onboarding/register_screen.dart';
import '../../presentation/screens/main_shell/main_shell.dart';
import '../../presentation/screens/home/home_screen.dart';
import '../../presentation/screens/home/burger_detail_screen.dart';
import '../../presentation/screens/search/search_screen.dart';
import '../../presentation/screens/cart/cart_screen.dart';
import '../../presentation/screens/cart/order_complete_screen.dart';
import '../../presentation/screens/mypage/mypage_screen.dart';
import '../../presentation/screens/mypage/profile_edit_screen.dart';
import '../../presentation/screens/news/news_detail_screen.dart';
import '../../presentation/screens/support/licenses_screen.dart';
import '../../presentation/screens/support/support_screen.dart';
import '../../presentation/screens/orders/order_status_screen.dart';

class _RouterNotifier extends ChangeNotifier {
  _RouterNotifier(this._ref) {
    _ref.listen<AuthState>(authViewModelProvider, (_, next) {
      _isLoggedIn = next.isLoggedIn;
      notifyListeners();
    });
    _isLoggedIn = _ref.read(authViewModelProvider).isLoggedIn;
  }

  final Ref _ref;
  bool _isLoggedIn = false;

  String? redirect(BuildContext context, GoRouterState state) {
    final onAuthScreen = state.matchedLocation == '/onboarding' ||
        state.matchedLocation == '/register';

    if (!_isLoggedIn && !onAuthScreen) return '/onboarding';
    if (_isLoggedIn && onAuthScreen) return '/home';
    return null;
  }
}

final routerProvider = Provider<GoRouter>((ref) {
  final notifier = _RouterNotifier(ref);
  ref.onDispose(notifier.dispose);

  // AuthInterceptor が TOKEN_INVALID / TOKEN_REUSE_DETECTED / USER_DEACTIVATED /
  // refresh 失敗を検知すると onSignOut が呼ばれる。ここで authViewModel を
  // ログアウト扱いに切り替え、GoRouter の redirect が /onboarding へ飛ばす。
  // onSignOut は Interceptor スレッドから非同期に呼ばれるので UI スレッド
  // (Notifier の state 更新) で受けるよう書く。
  ref.read(authStoreProvider).onSignOut = () {
    ref.read(authViewModelProvider.notifier).setLoggedOut();
  };

  return GoRouter(
    initialLocation: '/home',
    refreshListenable: notifier,
    redirect: notifier.redirect,
    routes: [
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/password-reset',
        builder: (context, state) => const PasswordResetScreen(),
      ),
      ShellRoute(
        builder: (context, state, child) => MainShell(child: child),
        routes: [
          GoRoute(
            path: '/home',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: HomeScreen()),
          ),
          GoRoute(
            path: '/search',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: SearchScreen()),
          ),
          GoRoute(
            path: '/cart',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: CartScreen()),
          ),
          GoRoute(
            path: '/mypage',
            pageBuilder: (context, state) =>
                const NoTransitionPage(child: MypageScreen()),
          ),
        ],
      ),
      GoRoute(
        path: '/burger/:id',
        builder: (context, state) =>
            BurgerDetailScreen(burgerId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/profile/edit',
        builder: (context, state) => const ProfileEditScreen(),
      ),
      GoRoute(
        path: '/support',
        builder: (context, state) => const SupportScreen(),
      ),
      GoRoute(
        path: '/licenses',
        builder: (context, state) => const LicensesScreen(),
      ),
      GoRoute(
        path: '/news/:id',
        builder: (context, state) =>
            NewsDetailScreen(newsId: state.pathParameters['id']!),
      ),
      GoRoute(
        path: '/order-complete/:orderId',
        builder: (context, state) =>
            OrderCompleteScreen(orderId: state.pathParameters['orderId']!),
      ),
      GoRoute(
        path: '/order-status/:orderId',
        builder: (context, state) =>
            OrderStatusScreen(orderId: state.pathParameters['orderId']!),
      ),
    ],
  );
});
