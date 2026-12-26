import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/burger.dart';
import '../data/models/category.dart';
import '../providers/providers.dart';

/// 検索 + 閲覧の 2 モードを持つ画面の状態。
///
/// - `hasQuery == true` → 検索モード (`results` / `isLoading` / `error`)
/// - `hasQuery == false` → 閲覧モード (`categories` + `browseBurgers` +
///   `selectedCategoryId`)
///
/// どちらも GET /burgers 系のレスポンスだけで構成する (mock 固有フィールドは参照しない)。
class SearchState {
  final String query;
  final List<Burger> results;
  final bool isLoading;
  final String? error;

  /// 最近の検索キーワード (最新順)。SearchHistoryService から load される。
  final List<String> history;

  /// カテゴリ一覧 (GET /categories)。閲覧モードの chip 行に使う。
  final List<BurgerCategory> categories;

  /// 閲覧モードで表示する商品一覧。`selectedCategoryId == null` のとき
  /// 全商品、それ以外はそのカテゴリに限定。
  final List<Burger> browseBurgers;
  final String? selectedCategoryId;

  /// 閲覧モード用の読み込み中フラグ (検索の isLoading とは独立)。
  final bool isBrowseLoading;

  const SearchState({
    this.query = '',
    this.results = const [],
    this.isLoading = false,
    this.error,
    this.history = const [],
    this.categories = const [],
    this.browseBurgers = const [],
    this.selectedCategoryId,
    this.isBrowseLoading = false,
  });

  bool get hasQuery => query.isNotEmpty;
  bool get hasResults => results.isNotEmpty;

  SearchState copyWith({
    String? query,
    List<Burger>? results,
    bool? isLoading,
    String? error,
    bool clearError = false,
    List<String>? history,
    List<BurgerCategory>? categories,
    List<Burger>? browseBurgers,
    Object? selectedCategoryId = _unset,
    bool? isBrowseLoading,
  }) {
    return SearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      history: history ?? this.history,
      categories: categories ?? this.categories,
      browseBurgers: browseBurgers ?? this.browseBurgers,
      selectedCategoryId: selectedCategoryId == _unset
          ? this.selectedCategoryId
          : selectedCategoryId as String?,
      isBrowseLoading: isBrowseLoading ?? this.isBrowseLoading,
    );
  }
}

/// `copyWith` で null を明示的に渡したい (= 「すべて」に戻す) 場合と、
/// 「既存値を維持」したい場合を区別するためのセンチネル。
const _unset = Object();

final searchViewModelProvider =
    NotifierProvider<SearchViewModel, SearchState>(SearchViewModel.new);

class SearchViewModel extends Notifier<SearchState> {
  @override
  SearchState build() {
    // 履歴の非同期ロード + 閲覧モードの初期データ取得を並列で発火
    _loadHistory();
    _loadBrowse();
    return const SearchState(isBrowseLoading: true);
  }

  Future<void> _loadHistory() async {
    final items = await ref.read(searchHistoryServiceProvider).all();
    if (items.isNotEmpty) {
      state = state.copyWith(history: items);
    }
  }

  Future<void> _loadBrowse() async {
    try {
      final repo = ref.read(burgerRepositoryProvider);
      final results = await Future.wait([
        repo.getCategories(),
        repo.getBurgers(),
      ]);
      state = state.copyWith(
        categories: results[0] as List<BurgerCategory>,
        browseBurgers: results[1] as List<Burger>,
        isBrowseLoading: false,
      );
    } catch (e) {
      // 閲覧モードの失敗は error 欄を共有せず、空リストで静かにフォールバック。
      // 検索機能自体は使えるようにしておく。
      state = state.copyWith(isBrowseLoading: false);
    }
  }

  /// `null` を渡すと「すべて」、カテゴリ ID を渡すとそのカテゴリに絞る。
  Future<void> selectCategory(String? categoryId) async {
    state = state.copyWith(
      selectedCategoryId: categoryId,
      isBrowseLoading: true,
    );
    try {
      final repo = ref.read(burgerRepositoryProvider);
      final burgers = categoryId == null
          ? await repo.getBurgers()
          : await repo.getBurgersByCategory(categoryId);
      state = state.copyWith(
        browseBurgers: burgers,
        isBrowseLoading: false,
      );
    } catch (_) {
      state = state.copyWith(isBrowseLoading: false);
    }
  }

  Future<void> search(String query) async {
    state = state.copyWith(query: query, isLoading: true, clearError: true);

    if (query.isEmpty) {
      state = state.copyWith(results: [], isLoading: false);
      return;
    }

    try {
      final results = await ref.read(burgerRepositoryProvider).searchBurgers(
            query,
          );
      state = state.copyWith(results: results, isLoading: false);
      // 成功した検索だけを履歴に残す (0 件でも成功とみなす = UX 的に有用)
      final updated = await ref.read(searchHistoryServiceProvider).add(query);
      state = state.copyWith(history: updated);
    } catch (e) {
      state = state.copyWith(
        results: [],
        isLoading: false,
        error: e.toString(),
      );
    }
  }

  Future<void> removeFromHistory(String query) async {
    final updated =
        await ref.read(searchHistoryServiceProvider).remove(query);
    state = state.copyWith(history: updated);
  }

  Future<void> clearHistory() async {
    await ref.read(searchHistoryServiceProvider).clear();
    state = state.copyWith(history: const []);
  }

  void clearSearch() {
    // query / results はリセット。履歴 / categories / browseBurgers は保持する。
    state = state.copyWith(
      query: '',
      results: const [],
      isLoading: false,
      clearError: true,
    );
  }
}
