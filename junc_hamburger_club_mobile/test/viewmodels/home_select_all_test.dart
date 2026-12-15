// HomeViewModel.selectCategory(null) が全バーガーを読み、
// selectedCategoryId を null に戻すことを検証する。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/burger.dart';
import 'package:junc_hamburger_club/data/models/category.dart';
import 'package:junc_hamburger_club/data/repositories/burger_repository.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/home_viewmodel.dart';

class _FakeBurgerRepo implements BurgerRepository {
  int getBurgersCalls = 0;
  int getByCategoryCalls = 0;

  @override
  Future<List<Burger>> getBurgers() async {
    getBurgersCalls++;
    return const [
      Burger(id: 'A', categoryId: '1', name: 'All-1', description: '', price: 100),
      Burger(id: 'B', categoryId: '2', name: 'All-2', description: '', price: 200),
    ];
  }

  @override
  Future<List<Burger>> getPopularBurgers() async => const [
        Burger(id: 'P', categoryId: '1', name: 'Pop-1', description: '', price: 999),
      ];

  @override
  Future<List<Burger>> getBurgersByCategory(String categoryId) async {
    getByCategoryCalls++;
    return const [
      Burger(id: 'C', categoryId: '1', name: 'Cat-1', description: '', price: 300),
    ];
  }

  @override
  Future<List<Burger>> searchBurgers(String query) async => const [];

  @override
  Future<Burger?> getBurgerById(String id) async => null;

  @override
  Future<List<BurgerCategory>> getCategories() async => const [
        BurgerCategory(id: '1', name: 'Cat1', emoji: '🍔', description: ''),
      ];
}

void main() {
  test('selectCategory(null) → getBurgers() を呼び categoryBurgers を全件に置換',
      () async {
    final fake = _FakeBurgerRepo();
    final container = ProviderContainer(overrides: [
      burgerRepositoryProvider.overrideWith((_) => fake),
    ]);
    addTearDown(container.dispose);

    // 初期ロードを完了させる
    await container.read(homeViewModelProvider.future);
    // 初期は categories.first を選ぶ → getByCategoryCalls が +1
    expect(fake.getByCategoryCalls, 1);

    await container
        .read(homeViewModelProvider.notifier)
        .selectCategory(null);

    final state = container.read(homeViewModelProvider).value!;
    expect(state.selectedCategoryId, isNull);
    expect(state.categoryBurgers.length, 2);
    expect(fake.getBurgersCalls, 1);
  });

  test('selectCategory(categoryId) → getBurgersByCategory を呼ぶ', () async {
    final fake = _FakeBurgerRepo();
    final container = ProviderContainer(overrides: [
      burgerRepositoryProvider.overrideWith((_) => fake),
    ]);
    addTearDown(container.dispose);

    await container.read(homeViewModelProvider.future);
    fake.getByCategoryCalls = 0;

    await container.read(homeViewModelProvider.notifier).selectCategory('1');

    final state = container.read(homeViewModelProvider).value!;
    expect(state.selectedCategoryId, '1');
    expect(fake.getByCategoryCalls, 1);
    expect(state.categoryBurgers.first.id, 'C');
  });
}
