import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/error_mapping.dart';
import '../models/burger.dart';
import '../models/cart.dart';
import 'cart_repository.dart';

/// user-api 経由のカート Repository。
///
/// エンドポイントは `cart.routes.ts` と 1:1:
/// - GET    /cart         → `{items, subtotal, tax, total}`
/// - POST   /cart         → 新規追加 (同 shape を返す)
/// - PUT    /cart/:itemId → 数量変更 (同 shape を返す)
/// - DELETE /cart/:itemId → 削除     (同 shape を返す)
/// - DELETE /cart         → 全クリア (empty cart を返す)
///
/// **注意**: 一時期 `/cart/items` 配下にあると誤解した実装があり、write 系
/// 3 本が常に 404 → カートが空のまま見える不具合になっていた。
///
/// すべてサーバーが計算した subtotal/tax/total を含むエンベロープで返るため、
/// クライアント側では再計算しない。
class ApiCartRepository implements CartRepository {
  final ApiClient _client;

  ApiCartRepository(this._client);

  @override
  Future<Cart> getCart() async {
    try {
      final res = await _client.get<Map<String, dynamic>>(ApiConstants.cart);
      return Cart.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Cart> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  }) async {
    try {
      final res = await _client.post<Map<String, dynamic>>(
        ApiConstants.cart,
        data: {
          'burgerId': burger.id,
          'quantity': quantity,
          // server (cart.controller.ts addToCart) は `selectedOptionIds` を
          // 読む点に注意。`optionIds` だと必須グループのバリデーションで
          // 「選択ゼロ件」とみなされて 400 になる。
          if (optionIds != null && optionIds.isNotEmpty)
            'selectedOptionIds': optionIds,
        },
      );
      return Cart.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Cart> updateQuantity(String cartItemId, int quantity) async {
    try {
      final res = await _client.put<Map<String, dynamic>>(
        '${ApiConstants.cart}/$cartItemId',
        data: {'quantity': quantity},
      );
      return Cart.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Cart> removeFromCart(String cartItemId) async {
    try {
      final res = await _client.delete<Map<String, dynamic>>(
        '${ApiConstants.cart}/$cartItemId',
      );
      // DELETE もエンベロープを返す shape を想定。envelope 無しの 204 なら
      // 空 Cart を返す。
      final body = res.data;
      if (body is Map<String, dynamic> && body['data'] is Map<String, dynamic>) {
        return Cart.fromJson(body['data'] as Map<String, dynamic>);
      }
      return const Cart();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Cart> clearCart() async {
    try {
      final res = await _client.delete<Map<String, dynamic>>(ApiConstants.cart);
      final body = res.data;
      if (body is Map<String, dynamic> && body['data'] is Map<String, dynamic>) {
        return Cart.fromJson(body['data'] as Map<String, dynamic>);
      }
      return const Cart();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
