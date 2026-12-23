// ThemeModeNotifier の切替と永続化の統合検証。

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/services/theme_mode_service.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/theme_mode_viewmodel.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _buildContainer({Map<String, Object>? init}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  SharedPreferences.setMockInitialValues(init ?? {});
  final prefs = await SharedPreferences.getInstance();
  final container = ProviderContainer(overrides: [
    themeModeServiceProvider.overrideWith(
      (_) => ThemeModeService.forTest(prefs),
    ),
  ]);
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('初期値: SharedPreferences が空なら system', () async {
    final container = await _buildContainer();
    expect(container.read(themeModeProvider), ThemeMode.system);
  });

  test('初期値: 保存済み dark なら build 後に dark に遷移する', () async {
    final container = await _buildContainer(init: {'junc.themeMode': 'dark'});
    // build() 直後は system、非同期 load 完了を待つ
    container.read(themeModeProvider);
    await Future<void>.delayed(Duration.zero);
    expect(container.read(themeModeProvider), ThemeMode.dark);
  });

  test('set(light): state と SharedPreferences の両方が更新される', () async {
    final container = await _buildContainer();
    await container.read(themeModeProvider.notifier).set(ThemeMode.light);

    expect(container.read(themeModeProvider), ThemeMode.light);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('junc.themeMode'), 'light');
  });
}
