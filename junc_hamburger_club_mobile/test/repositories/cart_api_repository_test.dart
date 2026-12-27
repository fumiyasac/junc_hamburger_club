// ApiCartRepository のテスト (Cart エンベロープ返し)。

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:junc_hamburger_club/core/services/api_client.dart';
import 'package:junc_hamburger_club/core/services/api_exception.dart';
import 'package:junc_hamburger_club/data/repositories/cart_api_repository.dart';

import '../helpers/fixtures.dart';

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late ApiCartRepository repo;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    adapter = DioAdapter(dio: dio);
    repo = ApiCartRepository(ApiClient.forTest(dio));
  });

  test('getCart: 200 → Cart (items + サーバー計算 totals) を返す', () async {
    adapter.onGet(
      '/cart',
      (server) => server.reply(200, loadFixture('cart.json')),
    );

    final cart = await repo.getCart();

    expect(cart.items, isNotEmpty);
    expect(cart.items.first.burgerName, isNotEmpty);
    expect(cart.subtotal, 980);
    expect(cart.tax, 98);
    expect(cart.total, 1078);
  });

  test('getCart: 401 TOKEN_INVALID → TokenInvalidException', () async {
    adapter.onGet(
      '/cart',
      (server) => server.reply(401, loadFixture('errors/token_invalid.json')),
    );

    expect(repo.getCart(), throwsA(isA<TokenInvalidException>()));
  });

  test('clearCart: DELETE → GET /cart で空エンベロープを再取得して返す', () async {
    // サーバの DELETE /cart は {success, message} のみを返し Cart 全容は
    // 返さないため、本 Repository は直後に GET /cart で最新エンベロープを
    // 取り直す契約。(cart_api_repository.dart docstring 参照)
    adapter
      ..onDelete(
        '/cart',
        (server) => server.reply(200, {'success': true, 'message': 'cleared'}),
      )
      ..onGet(
        '/cart',
        (server) => server.reply(200, {
          'success': true,
          'data': {'items': [], 'subtotal': 0, 'tax': 0, 'total': 0},
        }),
      );

    final cart = await repo.clearCart();
    expect(cart.isEmpty, isTrue);
    expect(cart.total, 0);
  });
}
