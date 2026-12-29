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

  @override
  Future<NewsDetail?> getNewsById(String id) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final item = mockNews.where((n) => n.id == id).firstOrNull;
    if (item == null) return null;
    // mockNews は excerpt のみ保持しているので、body には excerpt を 3 回繰り返す
    // ダミー markdown を返す (詳細画面の見た目確認用)。
    return NewsDetail(
      id: item.id,
      title: item.title,
      category: item.category,
      body: '${item.excerpt}\n\n---\n\n${item.excerpt}\n\n${item.excerpt}',
      publishedAt: item.publishedAt,
    );
  }
}
