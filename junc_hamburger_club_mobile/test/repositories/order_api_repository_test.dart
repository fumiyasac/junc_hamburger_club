// ApiOrderRepository のテスト。
// Idempotency-Key の存在検証 (値は UUID v4 のパターン) + ドメインエラー変換 +
// 詳細 / 一覧 / current の shape 対応を確認。

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:junc_hamburger_club/core/services/api_client.dart';
import 'package:junc_hamburger_club/core/services/api_exception.dart';
import 'package:junc_hamburger_club/data/repositories/order_api_repository.dart';

import '../helpers/fixtures.dart';

final _uuidRegex = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
);

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late ApiOrderRepository repo;
  late String? capturedIdempotencyKey;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    // adapter 前に Interceptor を仕込むとリクエストヘッダを捕捉できる
    capturedIdempotencyKey = null;
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) {
        capturedIdempotencyKey =
            options.headers['Idempotency-Key']?.toString();
        handler.next(options);
      },
    ));
    // URL+method のみでマッチ (任意のヘッダ・body を許容) にして、
    // Idempotency-Key 検証とレスポンスマッピングを分離する。
    adapter = DioAdapter(
      dio: dio,
      matcher: const UrlRequestMatcher(matchMethod: true),
    );
    repo = ApiOrderRepository(ApiClient.forTest(dio));
  });

  test('createOrder: Idempotency-Key に UUID v4 形式の値を付与する', () async {
    adapter.onPost(
      '/orders',
      (server) => server.reply(201, loadFixture('order_create.json')),
    );

    final order = await repo.createOrder([]);

    expect(order.orderNumber, isNotEmpty);
    expect(capturedIdempotencyKey, isNotNull);
    expect(capturedIdempotencyKey, matches(_uuidRegex));
  });

  test('createOrder: CART_EMPTY → CartEmptyException', () async {
    adapter.onPost(
      '/orders',
      (server) => server.reply(409, {
        'success': false,
        'error': {'code': 'CART_EMPTY', 'message': 'カートが空です'},
      }),
    );

    expect(repo.createOrder([]), throwsA(isA<CartEmptyException>()));
  });

  test('createOrder: PICKUP_SLOT_FULL → PickupSlotFullException', () async {
    adapter.onPost(
      '/orders',
      (server) => server.reply(409, {
        'success': false,
        'error': {
          'code': 'PICKUP_SLOT_FULL',
          'message': 'この時間帯は予約がいっぱいです',
          'details': {'slotAt': '2026-12-01T12:00:00+09:00'},
        },
      }),
    );

    expect(repo.createOrder([]), throwsA(isA<PickupSlotFullException>()));
  });

  test('getOrderById: 200 → Order (fat shape)', () async {
    adapter.onGet(
      '/orders/42',
      (server) => server.reply(200, loadFixture('order_detail.json')),
    );

    final order = await repo.getOrderById('42');

    expect(order, isNotNull);
    expect(order!.pickupAt, isA<DateTime>());
    expect(order.items.first.options, isNotNull);
  });

  test('getOrderById: 404 → null', () async {
    adapter.onGet(
      '/orders/999',
      (server) => server.reply(404, {
        'success': false,
        'error': {'code': 'ORDER_NOT_FOUND', 'message': 'not found'},
      }),
    );

    final order = await repo.getOrderById('999');
    expect(order, isNull);
  });

  test('getOrderHistory: 200 → List<Order> (slim shape)', () async {
    adapter.onGet(
      '/orders',
      (server) => server.reply(200, loadFixture('orders_list.json')),
    );

    final list = await repo.getOrderHistory();

    expect(list, isNotEmpty);
    expect(list.first.items.first.optionCount, isNotNull);
  });

  test('getCurrentOrder: 404 → null', () async {
    adapter.onGet(
      '/orders/current',
      (server) => server.reply(404, {
        'success': false,
        'error': {'code': 'ORDER_NOT_FOUND', 'message': 'no current order'},
      }),
    );

    final order = await repo.getCurrentOrder();
    expect(order, isNull);
  });

  test('cancelOrder: PUT → GET /orders/:id で最新 Order を取り直して返す',
      () async {
    // server (order.controller.ts cancelOrder) は `{success, message}` だけで
    // Order 本体を返さないので、Repository は PUT 直後に GET /orders/:id を
    // 続けて呼び、最新 Order を取り直す契約。
    adapter
      ..onPut(
        '/orders/o123/cancel',
        (server) =>
            server.reply(200, {'success': true, 'message': 'Order cancelled'}),
      )
      ..onGet(
        '/orders/o123',
        (server) => server.reply(200, {
          'success': true,
          'data': {
            'id': 'o123',
            'orderNumber': 'JUNC-20261219-0001',
            'status': 'cancelled',
            'items': <dynamic>[],
            'totalAmount': 1000,
            'taxAmount': 90,
            'createdAt': '2026-12-19T12:00:00+09:00',
          },
        }),
      );

    final order = await repo.cancelOrder('o123');

    expect(order.id, 'o123');
    expect(order.status.name, 'cancelled');
  });

  test(
      'cancelOrder: 409 ORDER_CANCEL_NOT_ALLOWED → OrderCancelNotAllowedException',
      () async {
    adapter.onPut(
      '/orders/o456/cancel',
      (server) => server.reply(409, {
        'success': false,
        'error': {
          'code': 'ORDER_CANCEL_NOT_ALLOWED',
          'message': '現在のステータスではキャンセルできません',
          'details': {'currentStatus': 'preparing'},
        },
      }),
    );

    expect(
      repo.cancelOrder('o456'),
      throwsA(isA<OrderCancelNotAllowedException>()),
    );
  });
}
