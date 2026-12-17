import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/error_mapping.dart';
import '../models/burger.dart';
import '../models/cart_item.dart';
import 'cart_repository.dart';

/// user-api 経由のカート Repository。
///
/// - GET /cart → `{items, subtotal, tax, total}`
/// - POST /cart/items → 新規追加
/// - PATCH /cart/items/:id → 数量変更
/// - DELETE /cart/items/:id → 削除
/// - DELETE /cart → 全クリア
///
/// 変更系 (add/update/remove) はレスポンスの `data.items` から対象 item を
/// 取り出して返す。該当 item が見つからない場合は呼び出し元が getCartItems を
/// 追従する前提。
class ApiCartRepository implements CartRepository {
  final ApiClient _client;

  ApiCartRepository(this._client);

  @override
  Future<List<CartItem>> getCartItems() async {
    try {
      final res = await _client.get<Map<String, dynamic>>(ApiConstants.cart);
      final data = res.data!['data'] as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>?) ?? const [];
      return items
          .map((e) => CartItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<CartItem> addToCart(
    Burger burger,
    int quantity, {
    List<String>? optionIds,
  }) async {
    try {
      final res = await _client.post<Map<String, dynamic>>(
        '${ApiConstants.cart}/items',
        data: {
          'burgerId': burger.id,
          'quantity': quantity,
          if (optionIds != null && optionIds.isNotEmpty)
            'optionIds': optionIds,
        },
      );
      return _pickItemForBurger(res.data!, burger.id);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<CartItem> updateQuantity(String cartItemId, int quantity) async {
    try {
      final res = await _client.put<Map<String, dynamic>>(
        '${ApiConstants.cart}/items/$cartItemId',
        data: {'quantity': quantity},
      );
      return _pickItemById(res.data!, cartItemId);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> removeFromCart(String cartItemId) async {
    try {
      await _client.delete<Map<String, dynamic>>(
        '${ApiConstants.cart}/items/$cartItemId',
      );
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<void> clearCart() async {
    try {
      await _client.delete<Map<String, dynamic>>(ApiConstants.cart);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  CartItem _pickItemForBurger(Map<String, dynamic> body, String burgerId) {
    final items =
        ((body['data'] as Map<String, dynamic>)['items'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
    final match = items.where((e) => e['burgerId'].toString() == burgerId);
    return CartItem.fromJson(match.isNotEmpty ? match.first : items.last);
  }

  CartItem _pickItemById(Map<String, dynamic> body, String cartItemId) {
    final items =
        ((body['data'] as Map<String, dynamic>)['items'] as List<dynamic>)
            .cast<Map<String, dynamic>>();
    final match = items.where((e) => e['id'].toString() == cartItemId);
    return CartItem.fromJson(match.isNotEmpty ? match.first : items.first);
  }
}
