// SearchViewModel の挙動を Repository 層のスタブで検証する。
// 実 API 配線は ApiBurgerRepository の既存テスト (burger_repository_test.dart)
// でカバーしているため、ここでは ViewModel 固有の UX ルールに絞る。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/data/models/category.dart';
import 'package:junc_hamburger_club/data/repositories/burger_repository.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/search_viewmodel.dart';

class _FakeBurgerRepo implements BurgerRepository {
  final List<Burger> toReturn;
  final Object? toThrow;
  int searchCalls = 0;
  String? lastQuery;

  _FakeBurgerRepo({this.toReturn = const [], this.toThrow});

  @override
  Future<List<Burger>> searchBurgers(String query) async {
    searchCalls++;
    lastQuery = query;
    if (toThrow != null) throw toThrow!;
    return toReturn;
  }

  @override
  Future<List<Burger>> getBurgers() async => const [];
  @override
  Future<List<Burger>> getPopularBurgers() async => const [];
  @override
  Future<List<Burger>> getBurgersByCategory(String categoryId) async => const [];
  @override
  Future<Burger?> getBurgerById(String id) async => null;
  @override
  Future<List<BurgerCategory>> getCategories() async => const [];
}

ProviderContainer _buildContainer(_FakeBurgerRepo repo) {
  final container = ProviderContainer(overrides: [
    burgerRepositoryProvider.overrideWith((_) => repo),
  ]);
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('search(query): repo.searchBurgers にクエリを渡し results をセットする', () async {
    final fake = _FakeBurgerRepo(
      toReturn: const [
        Burger(
          id: '1',
          categoryId: '1',
          name: 'チーズバーガー',
          description: '',
          price: 500,
        ),
      ],
    );
    final container = _buildContainer(fake);

    await container.read(searchViewModelProvider.notifier).search('チーズ');

    expect(fake.lastQuery, 'チーズ');
    expect(container.read(searchViewModelProvider).results.length, 1);
    expect(container.read(searchViewModelProvider).results.first.id, '1');
    expect(container.read(searchViewModelProvider).isLoading, isFalse);
  });

  test('search(""): repo を呼ばず results をクリアする', () async {
    final fake = _FakeBurgerRepo();
    final container = _buildContainer(fake);

    await container.read(searchViewModelProvider.notifier).search('');

    expect(fake.searchCalls, 0);
    expect(container.read(searchViewModelProvider).results, isEmpty);
    expect(container.read(searchViewModelProvider).isLoading, isFalse);
  });

  test('search 失敗 → error を state に積み、results は空', () async {
    final fake = _FakeBurgerRepo(toThrow: Exception('boom'));
    final container = _buildContainer(fake);

    await container.read(searchViewModelProvider.notifier).search('q');

    final s = container.read(searchViewModelProvider);
    expect(s.error, contains('boom'));
    expect(s.results, isEmpty);
    expect(s.isLoading, isFalse);
  });

  test('clearSearch: 初期 state に戻す', () async {
    final fake = _FakeBurgerRepo(
      toReturn: const [
        Burger(
          id: '1',
          categoryId: '1',
          name: 'x',
          description: '',
          price: 100,
        ),
      ],
    );
    final container = _buildContainer(fake);

    await container.read(searchViewModelProvider.notifier).search('x');
    container.read(searchViewModelProvider.notifier).clearSearch();

    final s = container.read(searchViewModelProvider);
    expect(s.query, '');
    expect(s.results, isEmpty);
    expect(s.error, isNull);
  });
}
