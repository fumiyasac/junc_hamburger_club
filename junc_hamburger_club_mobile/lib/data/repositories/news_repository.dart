import '../models/news.dart';

/// user-api `/api/v1/news` を抽象化。
/// 本 PR のスコープはホーム用の最新 N 件取得のみ。
abstract class NewsRepository {
  Future<List<News>> getLatestNews({int limit = 3});
}
