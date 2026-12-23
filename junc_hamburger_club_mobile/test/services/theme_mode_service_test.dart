// ThemeModeService (SharedPreferences backed) の挙動検証。

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/services/theme_mode_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ThemeModeService> _freshService({Map<String, Object>? init}) async {
  SharedPreferences.setMockInitialValues(init ?? {});
  final prefs = await SharedPreferences.getInstance();
  return ThemeModeService.forTest(prefs);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('load: 未設定 → system', () async {
    final svc = await _freshService();
    expect(await svc.load(), ThemeMode.system);
  });

  test('load: 不正値 → system にフォールバック', () async {
    final svc = await _freshService(init: {'junc.themeMode': 'invalid'});
    expect(await svc.load(), ThemeMode.system);
  });

  test('save/load: light → light', () async {
    final svc = await _freshService();
    await svc.save(ThemeMode.light);
    expect(await svc.load(), ThemeMode.light);
  });

  test('save/load: dark → dark', () async {
    final svc = await _freshService();
    await svc.save(ThemeMode.dark);
    expect(await svc.load(), ThemeMode.dark);
  });
}
