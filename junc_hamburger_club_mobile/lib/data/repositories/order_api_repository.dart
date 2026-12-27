import 'package:dio/dio.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/error_mapping.dart';
import '../models/cart_item.dart';
import '../models/order.dart';
import 'order_repository.dart';

/// user-api 経由の Order Repository。
///
/// - `POST /orders`: サーバー側 cart から注文確定。
///   **Idempotency-Key は注文確定の試行ごとに UUID v4 を 1 つ生成**し、
///   ネットワーク失敗時の再送でも同じキーを使う (サーバーが冪等化)。
///   成功レスポンスが返ったら次回の注文で新しいキーを採番 (`createOrder` 呼び
///   直しで自動)。
/// - `GET /orders`: 一覧 (slim shape)
/// - `GET /orders/:id`: 詳細 (fat shape with options)
/// - `GET /orders/current`: 直近の「未完了」注文 (無ければ 404 → null)
///
/// `createOrder` の `items` 引数は Mock 向け API 互換のために受け取るが、
/// サーバー側は cart を自前で参照するので送信しない。
class ApiOrderRepository implements OrderRepository {
  final ApiClient _client;
  final Uuid _uuid;

  ApiOrderRepository(this._client, {Uuid? uuid}) : _uuid = uuid ?? const Uuid();

  @override
  Future<Order> createOrder(
    List<CartItem> items, {
    String? notes,
    String? pickupAt,
  }) async {
    final key = _uuid.v4();
    return _createWithKey(key, notes: notes, pickupAt: pickupAt);
  }

  Future<Order> _createWithKey(
    String key, {
    String? notes,
    String? pickupAt,
  }) async {
    try {
      final res = await _client.post<Map<String, dynamic>>(
        ApiConstants.orders,
        data: {
          if (notes != null) 'notes': notes,
          if (pickupAt != null) 'pickupAt': pickupAt,
        },
        options: Options(headers: {'Idempotency-Key': key}),
      );
      return Order.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Order?> getOrderById(String id) async {
    try {
      final res = await _client
          .get<Map<String, dynamic>>('${ApiConstants.orders}/$id');
      return Order.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw mapDioException(e);
    }
  }

  @override
  Future<Order?> getCurrentOrder() async {
    try {
      final res = await _client
          .get<Map<String, dynamic>>('${ApiConstants.orders}/current');
      return Order.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      throw mapDioException(e);
    }
  }

  @override
  Future<List<Order>> getOrderHistory() async {
    try {
      final res =
          await _client.get<Map<String, dynamic>>(ApiConstants.orders);
      final data = res.data!['data'] as Map<String, dynamic>;
      final orders = (data['orders'] as List<dynamic>?) ?? const [];
      return orders
          .map((e) => Order.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Order> cancelOrder(String id) async {
    try {
      // user-api `PUT /orders/:id/cancel` は `{success, message}` のみを返し、
      // 更新後の Order 本体は返さない。そのため直後に GET /orders/:id で
      // 最新 Order を取り直して呼び出し元に渡す。
      // (過去: 直接 res.data['data'] を Order.fromJson に流し込んでいたため、
      //  DB は更新成功しているにもかかわらず mobile 側でパース例外 →
      //  エラー SnackBar が表示される不具合になっていた。)
      await _client.put<Map<String, dynamic>>(
        '${ApiConstants.orders}/$id/cancel',
      );
      final res = await _client.get<Map<String, dynamic>>(
        '${ApiConstants.orders}/$id',
      );
      return Order.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
