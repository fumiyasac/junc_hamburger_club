import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/burger.dart';
import '../data/models/news.dart';
import '../providers/providers.dart';

/// ホーム画面の状態。Web のトップページと揃え、**API から取得できる**
/// 「人気バーガー (メニュー)」と「最新お知らせ」の 2 セクションのみを保持する。
class HomeState {
  final List<Burger> popularBurgers;
  final List<News> latestNews;

  const HomeState({
    this.popularBurgers = const [],
    this.latestNews = const [],
  });

  HomeState copyWith({
    List<Burger>? popularBurgers,
    List<News>? latestNews,
  }) {
    return HomeState(
      popularBurgers: popularBurgers ?? this.popularBurgers,
      latestNews: latestNews ?? this.latestNews,
    );
  }
}

final homeViewModelProvider =
    AsyncNotifierProvider<HomeViewModel, HomeState>(HomeViewModel.new);

class HomeViewModel extends AsyncNotifier<HomeState> {
  @override
  Future<HomeState> build() async {
    final burgerRepo = ref.read(burgerRepositoryProvider);
    final newsRepo = ref.read(newsRepositoryProvider);
    final results = await Future.wait([
      burgerRepo.getPopularBurgers(),
      newsRepo.getLatestNews(limit: 3),
    ]);
    return HomeState(
      popularBurgers: results[0] as List<Burger>,
      latestNews: results[1] as List<News>,
    );
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(build);
  }
}
