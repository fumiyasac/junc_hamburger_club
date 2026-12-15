// ApiCartRepository のテスト (getCartItems の happy path + エラー)。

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

  test('getCartItems: 200 → List<CartItem> を返す', () async {
    adapter.onGet(
      '/cart',
      (server) => server.reply(200, loadFixture('cart.json')),
    );

    final items = await repo.getCartItems();

    expect(items, isNotEmpty);
    expect(items.first.burgerName, isNotEmpty);
    expect(items.first.quantity, greaterThan(0));
  });

  test('getCartItems: 401 TOKEN_INVALID → TokenInvalidException', () async {
    adapter.onGet(
      '/cart',
      (server) => server.reply(401, loadFixture('errors/token_invalid.json')),
    );

    expect(repo.getCartItems(), throwsA(isA<TokenInvalidException>()));
  });

  test('clearCart: 204 → 完了 (例外を投げない)', () async {
    adapter.onDelete(
      '/cart',
      (server) => server.reply(204, null),
    );

    await repo.clearCart();
  });
}
