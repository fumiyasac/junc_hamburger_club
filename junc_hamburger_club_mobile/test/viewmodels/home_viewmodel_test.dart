// ViewModel テストのお手本。
// ProviderContainer + override で Repository を差し替えて、ローディング → 成功 /
// 失敗の状態遷移を検証する。Riverpod 3.x の AsyncValue (state.value / state.hasError)
// を使い、valueOrNull は使わない (禁止事項)。

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/data/models/category.dart';
import 'package:junc_hamburger_club/data/repositories/burger_repository.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/home_viewmodel.dart';

/// テスト用の BurgerRepository スタブ。
/// 返す値を constructor で差し替えて、成功 / 失敗シナリオを作る。
class _StubBurgerRepository implements BurgerRepository {
  _StubBurgerRepository({
    this.popularBurgers = const [],
    this.categories = const [],
    this.burgersByCategory = const {},
    this.throwOnPopular = false,
  });

  final List<Burger> popularBurgers;
  final List<BurgerCategory> categories;
  final Map<String, List<Burger>> burgersByCategory;
  final bool throwOnPopular;

  @override
  Future<List<Burger>> getBurgers() async => [];

  @override
  Future<List<Burger>> getPopularBurgers() async {
    if (throwOnPopular) throw Exception('network down');
    return popularBurgers;
  }

  @override
  Future<List<Burger>> getBurgersByCategory(String categoryId) async =>
      burgersByCategory[categoryId] ?? const [];

  @override
  Future<List<Burger>> searchBurgers(String query) async => const [];

  @override
  Future<Burger?> getBurgerById(String id) async =>
      popularBurgers.where((b) => b.id == id).firstOrNull;

  @override
  Future<List<BurgerCategory>> getCategories() async => categories;
}

void main() {
  const sampleBurger = Burger(
    id: '1',
    categoryId: '1',
    name: 'テストバーガー',
    description: '説明',
    price: 500,
  );
  const sampleCategory = BurgerCategory(id: '1', name: 'クラシック', emoji: '🍔');

  group('HomeViewModel', () {
    test('成功: popular / categories を取得し、selectedCategoryId が設定される', () async {
      final container = ProviderContainer(
        overrides: [
          burgerRepositoryProvider.overrideWithValue(
            _StubBurgerRepository(
              popularBurgers: [sampleBurger],
              categories: [sampleCategory],
              burgersByCategory: {'1': [sampleBurger]},
            ),
          ),
        ],
      );
      addTearDown(container.dispose);
      // Provider を alive に保つ (dispose during loading エラー回避)
      container.listen(homeViewModelProvider, (_, __) {});

      // 初回 build は AsyncLoading → AsyncData に遷移
      final asyncState = await container.read(homeViewModelProvider.future);
      expect(asyncState.popularBurgers, hasLength(1));
      expect(asyncState.categories, hasLength(1));
      expect(asyncState.selectedCategoryId, '1');
      expect(asyncState.categoryBurgers, hasLength(1));
      expect(asyncState.error, isNull);
    });

    test('失敗: Repository が throw すると AsyncError になる', () async {
      final container = ProviderContainer(
        overrides: [
          burgerRepositoryProvider.overrideWithValue(
            _StubBurgerRepository(throwOnPopular: true),
          ),
        ],
      );
      addTearDown(container.dispose);

      // AsyncError 遷移を listen で待つ (dispose during loading エラーを避けるため
      // read.future ではなく state 遷移そのものを観測する)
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
      expect(state.error, isNotNull);
    });

    test('selectCategory: 選択中カテゴリを変更すると categoryBurgers が入れ替わる', () async {
      const classicBurger = Burger(
        id: '1',
        categoryId: '1',
        name: 'クラシック',
        description: '',
        price: 500,
      );
      const gourmetBurger = Burger(
        id: '10',
        categoryId: '2',
        name: 'グルメ',
        description: '',
        price: 900,
      );
      final container = ProviderContainer(
        overrides: [
          burgerRepositoryProvider.overrideWithValue(
            _StubBurgerRepository(
              popularBurgers: [classicBurger],
              categories: const [
                BurgerCategory(id: '1', name: 'クラシック', emoji: '🍔'),
                BurgerCategory(id: '2', name: 'グルメ', emoji: '✨'),
              ],
              burgersByCategory: {
                '1': [classicBurger],
                '2': [gourmetBurger],
              },
            ),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(homeViewModelProvider.future);
      await container.read(homeViewModelProvider.notifier).selectCategory('2');

      final s = container.read(homeViewModelProvider).value!;
      expect(s.selectedCategoryId, '2');
      expect(s.categoryBurgers.map((b) => b.id), ['10']);
      expect(s.isCategoryLoading, isFalse);
    });
  });
}
