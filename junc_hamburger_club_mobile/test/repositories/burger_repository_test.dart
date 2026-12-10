// Repository テストのお手本。
//
// 現状: BurgerRepository は Mock 実装のみ (data/sources/mock_data.dart を返す)。
// このテストは "Mock Repository が契約どおりの型を返す" ことを 1 件確認する最小構成。
//
// 次タスク (flutter-api-integration) で ApiBurgerRepository が実装されたら、
// 下記 TODO コメントに従って以下に差し替える:
//   1. DioAdapter で /burgers に loadFixture('burgers_list.json') を返す mock をセット
//   2. ApiBurgerRepository(dio).getBurgers() を呼び、fixture の内容と一致することを検証
//   3. error.code=TOKEN_EXPIRED のレスポンスで ApiException<TokenExpired> が投げられること

import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/repositories/burger_repository.dart';

void main() {
  group('BurgerRepositoryImpl (mock)', () {
    late BurgerRepository repo;

    setUp(() {
      repo = BurgerRepositoryImpl();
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

  // TODO(flutter-api-integration): ApiBurgerRepository が実装されたら、
  //   test/helpers/test_dio.dart の buildTestDio() と DioAdapter で以下のパターンに置き換える。
  //
  //   test('/burgers のレスポンスを Burger List にマップできる', () async {
  //     final (dio, adapter) = buildTestDio();
  //     adapter.onGet('/burgers', (server) => server.reply(200, loadFixture('burgers_list.json')));
  //     final repo = ApiBurgerRepository(dio);
  //     final list = await repo.getBurgers();
  //     expect(list, isNotEmpty);
  //   });
  //
  //   test('TOKEN_EXPIRED で ApiException(TokenExpired) が throw される', () async {
  //     adapter.onGet('/users/me', (s) => s.reply(401, loadFixture('errors/token_expired.json')));
  //     expect(() => repo.getMe(), throwsA(isA<TokenExpired>()));
  //   });
}
