import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';
import 'data/models/user.dart';
import 'viewmodels/auth_viewmodel.dart';
import 'viewmodels/theme_mode_viewmodel.dart';
import 'providers/providers.dart';

/// アプリ全体の Semantics ツリーを常時有効化するためのハンドル。
/// Flutter はデフォルトで Semantics を遅延生成し、素の `Text` ウィジェット
/// の内容が iOS a11y に公開されないケースがある (特に Maestro の CI 実行
/// 環境で iOS シミュレータ 26 系を使うと顕著)。E2E からあらゆる Text を
/// 検索できるよう、起動時に Semantics を強制有効化し、アプリ生存期間中は
/// ハンドルを保持する。
// ignore: unused_element
late final SemanticsHandle _semanticsHandle;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  _semanticsHandle = SemanticsBinding.instance.ensureSemantics();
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
      overrides: [
        userRepositoryProvider,
      ],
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
