import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/burger.dart';
import '../providers/providers.dart';

class SearchState {
  final String query;
  final List<Burger> results;
  final bool isLoading;
  final String? error;

  /// 最近の検索キーワード (最新順)。SearchHistoryService から load される。
  final List<String> history;

  const SearchState({
    this.query = '',
    this.results = const [],
    this.isLoading = false,
    this.error,
    this.history = const [],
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
  }) {
    return SearchState(
      query: query ?? this.query,
      results: results ?? this.results,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
      history: history ?? this.history,
    );
  }
}

final searchViewModelProvider =
    NotifierProvider<SearchViewModel, SearchState>(SearchViewModel.new);

class SearchViewModel extends Notifier<SearchState> {
  @override
  SearchState build() {
    // 初回構築時に SharedPreferences から履歴を非同期で load (UI 側は
    // state.history を watch していれば完了後に自動再描画される)
    _loadHistory();
    return const SearchState();
  }

  Future<void> _loadHistory() async {
    final items =
        await ref.read(searchHistoryServiceProvider).all();
    if (items.isNotEmpty) {
      state = state.copyWith(history: items);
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
      final updated =
          await ref.read(searchHistoryServiceProvider).add(query);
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
    // query / results はリセットするが、履歴は保持する
    state = SearchState(history: state.history);
  }
}
