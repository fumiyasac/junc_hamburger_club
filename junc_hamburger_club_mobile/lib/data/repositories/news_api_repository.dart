import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/error_mapping.dart';
import '../models/news.dart';
import 'news_repository.dart';

/// user-api 相対パスで `/news` エンドポイントを呼ぶ。
///
/// レスポンスエンベロープ:
/// ```
/// { "success": true, "data": { "news": [...], "pagination": {...} } }
/// ```
class ApiNewsRepository implements NewsRepository {
  final ApiClient _client;

  ApiNewsRepository(this._client);

  @override
  Future<List<News>> getLatestNews({int limit = 3}) async {
    try {
      final res = await _client.get<Map<String, dynamic>>(
        ApiConstants.news,
        queryParameters: {'limit': limit},
      );
      final data = res.data!['data'] as Map<String, dynamic>;
      final list = data['news'] as List<dynamic>;
      return list
          .map((e) => News.fromJson(e as Map<String, dynamic>))
          .toList();
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
