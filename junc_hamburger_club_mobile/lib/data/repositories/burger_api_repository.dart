import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/error_mapping.dart';
import '../models/burger.dart';
import '../models/category.dart';
import 'burger_repository.dart';

/// user-api 相対パスでメニュー系エンドポイントを呼び出す Repository。
///
/// - レスポンスエンベロープ: `{ "success": true, "data": { ... } }`
/// - 詳細の envelope 構造は各 fixture (`test/fixtures/api/*.json`) を参照
/// - Dio の例外は `mapDioException` 経由で `ApiException` に変換してから投げる
class ApiBurgerRepository implements BurgerRepository {
  final ApiClient _client;

  ApiBurgerRepository(this._client);

  @override
  Future<List<Burger>> getBurgers() async {
    try {
      final res =
          await _client.get<Map<String, dynamic>>(ApiConstants.burgers);
      final data = res.data!['data'] as Map<String, dynamic>;
      final burgers = data['burgers'] as List<dynamic>;
      return burgers
          .map((e) => Burger.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<Burger>> getPopularBurgers() async {
    try {
      final res = await _client.get<Map<String, dynamic>>(
        ApiConstants.burgers,
        queryParameters: {'popular': true},
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      final burgers = data['burgers'] as List<dynamic>;
      return burgers
          .map((e) => Burger.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<Burger>> getBurgersByCategory(String categoryId) async {
    try {
      // user-api 側 (`burger.controller.ts getBurgers`) は query 名 `category`
      // を見る。`categoryId` だと無視されて全件が返るので注意。
      final res = await _client.get<Map<String, dynamic>>(
        ApiConstants.burgers,
        queryParameters: {'category': categoryId},
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      final burgers = data['burgers'] as List<dynamic>;
      return burgers
          .map((e) => Burger.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<List<Burger>> searchBurgers(String query) async {
    if (query.isEmpty) return [];
    try {
      // user-api は `/burgers/search?q=...` でのみ name/description/categoryName/
      // tag の全てを跨いで検索する。`/burgers?search=...` は name/description の
      // みで tag を見ない上、レスポンスも `{ burgers: [...] }` 形式。
      // 本アプリのタグ chip 検索を成立させるため /search 側を使う。
      final res = await _client.get<Map<String, dynamic>>(
        '${ApiConstants.burgers}/search',
        queryParameters: {'q': query},
      );
      final data = res.data!['data'] as List<dynamic>;
      return data
          .map((e) => Burger.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }

  @override
  Future<Burger?> getBurgerById(String id) async {
    try {
      final res = await _client
          .get<Map<String, dynamic>>('${ApiConstants.burgers}/$id');
      final data = res.data!['data'] as Map<String, dynamic>;
      return Burger.fromJson(data);
    } on DioException catch (e) {
      // 404 系 (RESOURCE_NOT_FOUND / BURGER_NOT_FOUND 等) は null にまとめる。
      // 他コードはそのまま ApiException として投げる。
      if (e.response?.statusCode == 404) return null;
      throw mapDioException(e);
    }
  }

  @override
  Future<List<BurgerCategory>> getCategories() async {
    try {
      final res =
          await _client.get<Map<String, dynamic>>(ApiConstants.categories);
      // `data` は配列 (/categories はそのまま List を返す shape)
      final categories = res.data!['data'] as List<dynamic>;
      return categories
          .map((e) => BurgerCategory.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
