import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// `ThemeMode` を SharedPreferences に永続化する軽量ストア。
///
/// 値は enum.name を文字列として保存するが、過去バージョンの値が無いか
/// 不正値の場合は安全に `ThemeMode.system` にフォールバックする。
class ThemeModeService {
  static const _key = 'junc.themeMode';

  final SharedPreferences? _prefsOverrideForTest;

  ThemeModeService() : _prefsOverrideForTest = null;

  ThemeModeService.forTest(SharedPreferences prefs)
      : _prefsOverrideForTest = prefs;

  Future<SharedPreferences> _prefs() async =>
      _prefsOverrideForTest ?? await SharedPreferences.getInstance();

  Future<ThemeMode> load() async {
    final prefs = await _prefs();
    final raw = prefs.getString(_key);
    return switch (raw) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
  }

  Future<void> save(ThemeMode mode) async {
    final prefs = await _prefs();
    await prefs.setString(_key, mode.name);
  }
}
