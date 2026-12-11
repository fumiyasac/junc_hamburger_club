// フィクスチャ読み込みヘルパ。
// test/fixtures/api/*.json を dart:io 経由で読む (テスト専用)。
// 使い方:
//   final json = loadFixture('burgers_list.json');
//   final data = json['data'] as Map<String, dynamic>;

import 'dart:convert';
import 'dart:io';

/// test/fixtures/api/ を基準にした相対パス。
///   loadFixture('burgers_list.json')
///   loadFixture('errors/token_invalid.json')
Map<String, dynamic> loadFixture(String relativePath) {
  final file = File('test/fixtures/api/$relativePath');
  if (!file.existsSync()) {
    throw StateError(
      'fixture not found: ${file.path}. '
      'scripts/record-fixtures.sh を再実行してください',
    );
  }
  return jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
}

/// `{success, data}` 封筒から data を取り出す。エラー fixture では ApiError を再現できる。
Map<String, dynamic> loadFixtureData(String relativePath) {
  final json = loadFixture(relativePath);
  final data = json['data'];
  if (data == null) {
    throw StateError('fixture $relativePath に data が無い (エラー fixture?)');
  }
  return data as Map<String, dynamic>;
}
