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
/// - GET    /cart         → `{items, subtotal, tax, total}` 全容を返す
/// - POST   /cart         → `{data: <追加した 1 件>}` のみ (Cart 全容は返さない)
/// - PUT    /cart/:itemId → `{success, message}` のみ
/// - DELETE /cart/:itemId → `{success, message}` のみ
/// - DELETE /cart         → `{success, message}` のみ
///
/// **重要**: write 系 (POST/PUT/DELETE) は Cart 全容を返さない設計なので、
/// このクラスでは write 成功後に必ず `_reloadCart()` (= GET /cart) を続けて
/// 呼び、常に最新の Cart エンベロープを呼び出し元に返す。
///
/// 過去の注意:
/// - 一時期 `/cart/items` 配下にあると誤解した実装があり、write 系が常に
///   404 → カートが空のまま見える不具合になっていた。
/// - 一時期 write 系レスポンスをそのまま `Cart.fromJson` に流し込む実装が
///   あったが、上記の通り shape が食い違うため追加後の cart が常に壊れて
///   見える不具合になっていた。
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
      await _client.post<Map<String, dynamic>>(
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
      // POST /cart は追加した 1 件しか返さないため、Cart 全容は GET で取り直す。
      return await _reloadCart();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Cart> updateQuantity(String cartItemId, int quantity) async {
    try {
      await _client.put<Map<String, dynamic>>(
        '${ApiConstants.cart}/$cartItemId',
        data: {'quantity': quantity},
      );
      return await _reloadCart();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Cart> removeFromCart(String cartItemId) async {
    try {
      await _client.delete<Map<String, dynamic>>(
        '${ApiConstants.cart}/$cartItemId',
      );
      return await _reloadCart();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Cart> clearCart() async {
    try {
      await _client.delete<Map<String, dynamic>>(ApiConstants.cart);
      // 全削除は仕様上必ず空になるが、他端末での同時更新等に備えて再取得する。
      return await _reloadCart();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  /// write 操作直後に GET /cart で最新エンベロープを取り直すヘルパ。
  /// 失敗時は呼び出し元の catch 節 (DioException → ApiException マッピング)
  /// にそのまま伝播する。
  Future<Cart> _reloadCart() async {
    final res = await _client.get<Map<String, dynamic>>(ApiConstants.cart);
    return Cart.fromJson(res.data!['data'] as Map<String, dynamic>);
  }
}
