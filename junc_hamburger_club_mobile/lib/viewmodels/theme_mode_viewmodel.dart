import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/providers.dart';

/// アプリ全体の ThemeMode を保持する Notifier。
/// 初期値は SharedPreferences からロードした値 (無ければ `system`)。
/// `set()` で切替 + 永続化する。
final themeModeProvider = NotifierProvider<ThemeModeNotifier, ThemeMode>(
  ThemeModeNotifier.new,
);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  /// user が明示的に `set()` した後は、後発の非同期 `_load()` が state を
  /// 上書きしないようにするフラグ。
  bool _userTouched = false;

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    final loaded = await ref.read(themeModeServiceProvider).load();
    if (_userTouched) return;
    if (loaded != state) {
      state = loaded;
    }
  }

  Future<void> set(ThemeMode mode) async {
    _userTouched = true;
    state = mode;
    await ref.read(themeModeServiceProvider).save(mode);
  }
}
