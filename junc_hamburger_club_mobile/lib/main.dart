import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'data/models/user.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/theme_mode_viewmodel.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
    ),
  );

  final prefs = await SharedPreferences.getInstance();
  final storedUserJson = prefs.getString('user_data');
  AppUser? storedUser;
  if (storedUserJson != null) {
    try {
      storedUser =
          AppUser.fromJson(jsonDecode(storedUserJson) as Map<String, dynamic>);
    } catch (_) {}
  }

  runApp(
    ProviderScope(
      // 以前ここに `overrides: [userRepositoryProvider,]` があったが、これは
      // override ではなく Provider インスタンスを列挙しているだけの no-op
      // (overrides は `Override` 型を要求、`overrideWithValue` 等で生成する)。
      // 本番では override を行わないため空リストを渡す。
      // テスト側の override は `integration_test/helpers/test_app.dart` で
      // 専用の `createTestApp(env)` を通して行う。
      child: _App(initialUser: storedUser),
    ),
  );
}

class _App extends ConsumerStatefulWidget {
  final AppUser? initialUser;

  const _App({this.initialUser});

  @override
  ConsumerState<_App> createState() => _AppState();
}

class _AppState extends ConsumerState<_App> {
  @override
  void initState() {
    super.initState();
    if (widget.initialUser != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(authViewModelProvider.notifier).setLoggedIn(widget.initialUser!);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);

    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: 'JUNC Hamburger Club',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
