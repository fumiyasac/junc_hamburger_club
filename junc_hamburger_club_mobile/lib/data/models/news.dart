/// user-api `/api/v1/news` 一覧レスポンスの要素。
///
/// `excerpt` は本文を 120 文字で畳んだサーバー側プレビュー (改行は半角スペース化)。
/// 詳細取得 (`/api/v1/news/:id`) は本 PR のスコープ外なので body は持たない。
class News {
  final String id;
  final String title;
  final NewsCategory category;
  final String excerpt;
  final DateTime publishedAt;

  const News({
    required this.id,
    required this.title,
    required this.category,
    required this.excerpt,
    required this.publishedAt,
  });

  factory News.fromJson(Map<String, dynamic> json) {
    return News(
      id: json['id'].toString(),
      title: json['title'] as String,
      category: NewsCategory.fromCode(json['category'] as String),
      excerpt: json['excerpt'] as String? ?? '',
      publishedAt: DateTime.parse(json['publishedAt'] as String),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'category': category.code,
        'excerpt': excerpt,
        'publishedAt': publishedAt.toIso8601String(),
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is News && id == other.id;

  @override
  int get hashCode => id.hashCode;
}

/// user-api `/api/v1/news/:id` 詳細レスポンス。一覧の `excerpt` が無い代わりに
/// 本文 `body` (未畳 markdown テキスト) と audit 用の `createdAt` / `updatedAt`
/// を持つ。モバイル詳細画面はまず `body` を単純表示する。
class NewsDetail {
  final String id;
  final String title;
  final NewsCategory category;
  final String body;
  final DateTime publishedAt;

  const NewsDetail({
    required this.id,
    required this.title,
    required this.category,
    required this.body,
    required this.publishedAt,
  });

  factory NewsDetail.fromJson(Map<String, dynamic> json) {
    return NewsDetail(
      id: json['id'].toString(),
      title: json['title'] as String,
      category: NewsCategory.fromCode(json['category'] as String),
      body: json['body'] as String? ?? '',
      publishedAt: DateTime.parse(json['publishedAt'] as String),
    );
  }
}

/// user-api 側 NewsCategory と対応 (`store` / `menu` / `campaign` / `app`)。
/// 未知コードは `other` に畳む。
enum NewsCategory {
  store('store', '店舗', '🏪'),
  menu('menu', 'メニュー', '🍔'),
  campaign('campaign', 'キャンペーン', '🎉'),
  app('app', 'アプリ', '📱'),
  other('other', 'お知らせ', '📰');

  const NewsCategory(this.code, this.label, this.emoji);

  final String code;
  final String label;
  final String emoji;

  static NewsCategory fromCode(String code) {
    for (final c in NewsCategory.values) {
      if (c.code == code) return c;
    }
    return NewsCategory.other;
  }
}
