// HomeViewModel のユニットテスト。
// 新構成 (popularBurgers + latestNews) の 2 セクションのみを保持することを検証する。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/data/models/category.dart';
import 'package:junc_hamburger_club/data/models/news.dart';
import 'package:junc_hamburger_club/data/repositories/burger_repository.dart';
import 'package:junc_hamburger_club/data/repositories/news_repository.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/home_viewmodel.dart';

class _StubBurgerRepo implements BurgerRepository {
  _StubBurgerRepo({this.popular = const [], this.throwOnPopular = false});
  final List<Burger> popular;
  final bool throwOnPopular;

  @override
  Future<List<Burger>> getBurgers() async => const [];
  @override
  Future<List<Burger>> getPopularBurgers() async {
    if (throwOnPopular) throw Exception('network down');
    return popular;
  }

  @override
  Future<List<Burger>> getBurgersByCategory(String categoryId) async =>
      const [];
  @override
  Future<List<Burger>> searchBurgers(String query) async => const [];
  @override
  Future<Burger?> getBurgerById(String id) async => null;
  @override
  Future<List<BurgerCategory>> getCategories() async => const [];
}

class _StubNewsRepo implements NewsRepository {
  _StubNewsRepo({this.news = const []});
  final List<News> news;

  @override
  Future<List<News>> getLatestNews({int limit = 3}) async =>
      news.take(limit).toList();

  @override
  Future<NewsDetail?> getNewsById(String id) async => null;
}

void main() {
  final sampleBurger = const Burger(
    id: '1',
    categoryId: '1',
    name: 'テストバーガー',
    description: '',
    price: 500,
    isPopular: true,
  );
  final sampleNews = News(
    id: 'n1',
    title: '新作登場',
    category: NewsCategory.menu,
    excerpt: 'サマリ',
    publishedAt: DateTime.parse('2026-12-20T10:00:00Z'),
  );

  group('HomeViewModel', () {
    test('成功: popularBurgers と latestNews が並列取得される', () async {
      final container = ProviderContainer(
        overrides: [
          burgerRepositoryProvider
              .overrideWithValue(_StubBurgerRepo(popular: [sampleBurger])),
          newsRepositoryProvider
              .overrideWithValue(_StubNewsRepo(news: [sampleNews])),
        ],
      );
      addTearDown(container.dispose);
      container.listen(homeViewModelProvider, (_, __) {});

      final state = await container.read(homeViewModelProvider.future);
      expect(state.popularBurgers, hasLength(1));
      expect(state.latestNews, hasLength(1));
      expect(state.popularBurgers.first.id, '1');
      expect(state.latestNews.first.id, 'n1');
    });

    test('失敗: burger repo が throw すると AsyncError になる', () async {
      final container = ProviderContainer(
        overrides: [
          burgerRepositoryProvider
              .overrideWithValue(_StubBurgerRepo(throwOnPopular: true)),
          newsRepositoryProvider.overrideWithValue(_StubNewsRepo()),
        ],
      );
      addTearDown(container.dispose);

      final errorReceived = Completer<AsyncValue<HomeState>>();
      container.listen<AsyncValue<HomeState>>(
        homeViewModelProvider,
        (_, next) {
          if (next.hasError && !errorReceived.isCompleted) {
            errorReceived.complete(next);
          }
        },
        fireImmediately: true,
      );

      final state = await errorReceived.future.timeout(
        const Duration(seconds: 5),
      );
      expect(state.hasError, isTrue);
    });
  });
}
