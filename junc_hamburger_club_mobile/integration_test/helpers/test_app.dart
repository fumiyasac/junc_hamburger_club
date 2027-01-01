import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:junc_hamburger_club/core/router/app_router.dart';
import 'package:junc_hamburger_club/core/theme/app_theme.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/auth_viewmodel.dart';

import 'test_environment.dart';

/// integration_test から起動する test-only root widget。
///
/// 本番 `main.dart` の `_App` は private なので再利用できない。ここで同じ
/// 構造 (`MaterialApp.router(routerConfig: routerProvider)`) を組み立て直し、
/// 以下だけを差し替える:
///
/// - Repository / AuthStore は [TestEnvironment] 側の Fake に override
/// - 初期ログイン済みシナリオでは `authViewModelProvider.notifier.setLoggedIn()`
///   を post-frame で呼び、router の redirect を /home に回収する
///
/// これにより、ViewModel / Router / Widget は本番コードを通して検証する。
Widget createTestApp(TestEnvironment env) {
  return ProviderScope(
    overrides: [
      userRepositoryProvider.overrideWithValue(env.userRepository),
      burgerRepositoryProvider.overrideWithValue(env.burgerRepository),
      cartRepositoryProvider.overrideWithValue(env.cartRepository),
      orderRepositoryProvider.overrideWithValue(env.orderRepository),
      pickupSlotRepositoryProvider
          .overrideWithValue(env.pickupSlotRepository),
      newsRepositoryProvider.overrideWithValue(env.newsRepository),
    ],
    child: _TestAppRoot(env: env),
  );
}

class _TestAppRoot extends ConsumerStatefulWidget {
  final TestEnvironment env;

  const _TestAppRoot({required this.env});

  @override
  ConsumerState<_TestAppRoot> createState() => _TestAppRootState();
}

class _TestAppRootState extends ConsumerState<_TestAppRoot> {
  @override
  void initState() {
    super.initState();
    final initial = widget.env.initialUser;
    final loc = widget.env.initialLocation;
    if (initial != null || loc != null) {
      // GoRouter の redirect は authViewModel の変化を listen しているので、
      // 初回フレームを 1 回描画した後に setLoggedIn → /home に自動遷移する。
      // 本番 main.dart と同じ順序 (post-frame で setLoggedIn) を踏襲する。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (initial != null) {
          ref.read(authViewModelProvider.notifier).setLoggedIn(initial);
        }
        // registeredUser シナリオのように onboarding を飛ばして直接
        // /register に着地させたい場合は router.go() を明示的に発火する。
        // auth が logged-out のまま /register に向かうのは redirect の
        // 「onAuthScreen」判定に合致するため許可される。
        if (loc != null) {
          ref.read(routerProvider).go(loc);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    return MaterialApp.router(
      title: 'JUNC Hamburger Club (test)',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      routerConfig: router,
    );
  }
}
