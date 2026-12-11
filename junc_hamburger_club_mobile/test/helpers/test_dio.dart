// Dio + http_mock_adapter のセットアップヘルパ。
// Repository テストで実 HTTP を発行せずフィクスチャを返すために使う。
//
// 使い方:
//   final (dio, adapter) = buildTestDio();
//   adapter.onGet('/burgers', (server) => server.reply(200, loadFixture('burgers_list.json')));
//   final repo = ApiBurgerRepository(dio);  // flutter-api-integration で実装予定
//   final list = await repo.getBurgers();

import 'package:dio/dio.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';

/// Base URL は `http://localhost` 固定。adapter は path ベースでマッチする。
(Dio, DioAdapter) buildTestDio() {
  final dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
  final adapter = DioAdapter(dio: dio);
  return (dio, adapter);
}
