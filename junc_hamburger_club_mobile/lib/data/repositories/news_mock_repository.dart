import '../models/news.dart';
import '../sources/mock_data.dart';
import 'news_repository.dart';

/// モック Repository。`mock_data.dart` の `mockNews` を publishedAt 降順で返す。
class MockNewsRepository implements NewsRepository {
  @override
  Future<List<News>> getLatestNews({int limit = 3}) async {
    await Future.delayed(const Duration(milliseconds: 180));
    final sorted = [...mockNews]
      ..sort((a, b) => b.publishedAt.compareTo(a.publishedAt));
    return sorted.take(limit).toList();
  }
}
