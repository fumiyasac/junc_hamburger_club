// Repository テスト:
// - MockBurgerRepository: 契約通りの型を返す最小確認
// - ApiBurgerRepository: http_mock_adapter で fixture を返し、
//   envelope のアンラップ / エラーコードマッピングを検証

import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/services/api_client.dart';
import 'package:junc_hamburger_club/core/services/api_exception.dart';
import 'package:junc_hamburger_club/data/repositories/burger_api_repository.dart';
import 'package:junc_hamburger_club/data/repositories/burger_mock_repository.dart';
import 'package:junc_hamburger_club/data/repositories/burger_repository.dart';

import '../helpers/fixtures.dart';
import '../helpers/test_dio.dart';

void main() {
  group('MockBurgerRepository', () {
    late BurgerRepository repo;

    setUp(() {
      repo = MockBurgerRepository();
    });

    test('getBurgers() が List<Burger> を返し、各要素が有効なフィールドを持つ', () async {
      final list = await repo.getBurgers();
      expect(list, isNotEmpty);
      final first = list.first;
      expect(first.id, isNotEmpty);
      expect(first.name, isNotEmpty);
      expect(first.price, greaterThan(0));
    });

    test('getBurgerById() 存在する ID → Burger、存在しない ID → null', () async {
      final existing = await repo.getBurgerById('1');
      expect(existing, isNotNull);
      expect(existing!.id, '1');

      final missing = await repo.getBurgerById('99999');
      expect(missing, isNull);
    });
  });

  group('ApiBurgerRepository', () {
    test('GET /burgers: 200 + fixture → List<Burger> をマップできる', () async {
      final (dio, adapter) = buildTestDio();
      adapter.onGet(
        '/burgers',
        (server) => server.reply(200, loadFixture('burgers_list.json')),
      );
      final client = ApiClient.forTest(dio);
      final repo = ApiBurgerRepository(client);

      final list = await repo.getBurgers();

      expect(list, isNotEmpty);
      expect(list.first.id, isNotEmpty);
      expect(list.first.name, isNotEmpty);
    });

    test('GET /burgers/:id: 200 + fixture → Burger を返す', () async {
      final (dio, adapter) = buildTestDio();
      adapter.onGet(
        '/burgers/1',
        (server) => server.reply(200, loadFixture('burger_detail.json')),
      );
      final repo = ApiBurgerRepository(ApiClient.forTest(dio));

      final burger = await repo.getBurgerById('1');

      expect(burger, isNotNull);
      expect(burger!.name, isNotEmpty);
    });

    test('GET /burgers/:id: 404 RESOURCE_NOT_FOUND → null を返す', () async {
      final (dio, adapter) = buildTestDio();
      adapter.onGet(
        '/burgers/99999',
        (server) => server.reply(404, loadFixture('errors/resource_not_found.json')),
      );
      final repo = ApiBurgerRepository(ApiClient.forTest(dio));

      final burger = await repo.getBurgerById('99999');

      expect(burger, isNull);
    });

    test('GET /burgers: 401 TOKEN_INVALID → TokenInvalidException を投げる',
        () async {
      final (dio, adapter) = buildTestDio();
      adapter.onGet(
        '/burgers',
        (server) =>
            server.reply(401, loadFixture('errors/token_invalid.json')),
      );
      final repo = ApiBurgerRepository(ApiClient.forTest(dio));

      expect(repo.getBurgers(), throwsA(isA<TokenInvalidException>()));
    });

    test('GET /categories: 200 + fixture → List<BurgerCategory> をマップできる',
        () async {
      final (dio, adapter) = buildTestDio();
      adapter.onGet(
        '/categories',
        (server) => server.reply(200, loadFixture('categories.json')),
      );
      final repo = ApiBurgerRepository(ApiClient.forTest(dio));

      final list = await repo.getCategories();

      expect(list, isNotEmpty);
      expect(list.first.id, isNotEmpty);
    });
  });
}
