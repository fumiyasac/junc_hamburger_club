// SearchHistoryService (SharedPreferences backed) の挙動検証。

import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/services/search_history_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<SearchHistoryService> _freshService() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  return SearchHistoryService.forTest(prefs);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('add: 空文字は無視される', () async {
    final svc = await _freshService();
    final r = await svc.add('   ');
    expect(r, isEmpty);
  });

  test('add: 先頭追加、重複は昇順移動', () async {
    final svc = await _freshService();
    await svc.add('a');
    await svc.add('b');
    await svc.add('c');
    expect(await svc.all(), ['c', 'b', 'a']);

    final after = await svc.add('b');
    expect(after, ['b', 'c', 'a']);
  });

  test('add: maxItems (10) を超えたら末尾から切り捨て', () async {
    final svc = await _freshService();
    for (var i = 0; i < 12; i++) {
      await svc.add('q$i');
    }
    final all = await svc.all();
    expect(all.length, 10);
    expect(all.first, 'q11');
    expect(all.last, 'q2');
  });

  test('remove: 指定の 1 件だけ消える', () async {
    final svc = await _freshService();
    await svc.add('a');
    await svc.add('b');
    await svc.remove('a');
    expect(await svc.all(), ['b']);
  });

  test('clear: 全消し', () async {
    final svc = await _freshService();
    await svc.add('a');
    await svc.clear();
    expect(await svc.all(), isEmpty);
  });
}
