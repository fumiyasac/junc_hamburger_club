import '../models/news.dart';

/// user-api `/api/v1/news` 系の抽象化。
abstract class NewsRepository {
  Future<List<News>> getLatestNews({int limit = 3});

  /// `GET /news/:id`。body (markdown) を含む詳細 1 件。未存在は null を返す
  /// (404 を例外ではなく null に畳む)。
  Future<NewsDetail?> getNewsById(String id);
}
