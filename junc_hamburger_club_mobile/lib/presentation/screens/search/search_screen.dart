import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/burger.dart';
import '../../../viewmodels/cart_viewmodel.dart';
import '../../../viewmodels/search_viewmodel.dart';
import '../../widgets/burger_card.dart';
import '../../widgets/shimmer_loading.dart';

/// 検索画面。GET /burgers?q=... を叩いて (ApiBurgerRepository 経由) 結果表示する。
///
/// - 400ms debounce で API 連打を抑制
/// - サジェスト chip をタップすると TextField にそのキーワードを入れて即検索
/// - エラー状態 (ApiException 含む) は再試行可能な UI で表示
/// - Maestro E2E 用の Semantics identifier を主要要素に付与
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;

  static const _suggestionTags = ['人気', 'ヘルシー', '辛い', 'プレミアム', 'ヴィーガン'];
  static const _debounceDuration = Duration(milliseconds: 400);

  @override
  void initState() {
    super.initState();
    // 検索画面に来た時点でキーボードを開く (タブ切替直後はキーボードは閉じたまま
    // にしたいケースもあるので requestFocus を遅延実行)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    _debounce?.cancel();
    super.dispose();
  }

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(_debounceDuration, () {
      if (!mounted) return;
      ref.read(searchViewModelProvider.notifier).search(query);
    });
  }

  /// サジェスト chip タップ: TextField にキーワードを入れて即検索 (debounce なし)
  void _applySuggestion(String tag) {
    _searchController.text = tag;
    _searchController.selection = TextSelection.fromPosition(
      TextPosition(offset: tag.length),
    );
    _debounce?.cancel();
    ref.read(searchViewModelProvider.notifier).search(tag);
    _focusNode.requestFocus();
  }

  void _clear() {
    _searchController.clear();
    _debounce?.cancel();
    ref.read(searchViewModelProvider.notifier).clearSearch();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final searchState = ref.watch(searchViewModelProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              child: Text(
                '🔍 バーガーを探す',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Semantics(
                identifier: 'search_input',
                child: TextField(
                  controller: _searchController,
                  focusNode: _focusNode,
                  onChanged: _onQueryChanged,
                  decoration: InputDecoration(
                    hintText: 'バーガー名・タグで検索...',
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.45),
                    ),
                    suffixIcon: searchState.hasQuery
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.45),
                            ),
                            onPressed: _clear,
                          )
                        : null,
                  ),
                  textInputAction: TextInputAction.search,
                ),
              ),
            ),
            Expanded(
              child: _SearchBody(
                searchState: searchState,
                suggestionTags: _suggestionTags,
                onSuggestionTap: _applySuggestion,
                onRetry: () => ref
                    .read(searchViewModelProvider.notifier)
                    .search(searchState.query),
                onRemoveHistory: (q) => ref
                    .read(searchViewModelProvider.notifier)
                    .removeFromHistory(q),
                onClearHistory: () => ref
                    .read(searchViewModelProvider.notifier)
                    .clearHistory(),
                onBurgerTap: (id) => context.push('/burger/$id'),
                onAddToCart: (burger) {
                  ref
                      .read(cartViewModelProvider.notifier)
                      .addToCart(burger, 1);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('${burger.name} をカートに追加しました 🛒'),
                      backgroundColor: AppColors.primary,
                      behavior: SnackBarBehavior.floating,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchBody extends StatelessWidget {
  final SearchState searchState;
  final List<String> suggestionTags;
  final ValueChanged<String> onSuggestionTap;
  final VoidCallback onRetry;
  final ValueChanged<String> onRemoveHistory;
  final VoidCallback onClearHistory;
  final ValueChanged<String> onBurgerTap;
  final ValueChanged<Burger> onAddToCart;

  const _SearchBody({
    required this.searchState,
    required this.suggestionTags,
    required this.onSuggestionTap,
    required this.onRetry,
    required this.onRemoveHistory,
    required this.onClearHistory,
    required this.onBurgerTap,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    if (!searchState.hasQuery) {
      return _EmptyPrompt(
        tags: suggestionTags,
        onTagTap: onSuggestionTap,
        history: searchState.history,
        onHistoryTap: onSuggestionTap,
        onRemoveHistory: onRemoveHistory,
        onClearHistory: onClearHistory,
      );
    }

    if (searchState.isLoading) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: GridView.count(
          crossAxisCount: 2,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.75,
          children: List.generate(4, (_) => const BurgerCardShimmer()),
        ),
      );
    }

    if (searchState.error != null) {
      return _ErrorView(message: searchState.error!, onRetry: onRetry);
    }

    if (!searchState.hasResults) {
      return _NoResults(query: searchState.query);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              '${searchState.results.length}件見つかりました',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.75,
              ),
              itemCount: searchState.results.length,
              itemBuilder: (context, i) {
                final burger = searchState.results[i];
                return BurgerCard(
                  burger: burger,
                  onTap: () => onBurgerTap(burger.id),
                  onAddToCart: () => onAddToCart(burger),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyPrompt extends StatelessWidget {
  final List<String> tags;
  final ValueChanged<String> onTagTap;
  final List<String> history;
  final ValueChanged<String> onHistoryTap;
  final ValueChanged<String> onRemoveHistory;
  final VoidCallback onClearHistory;

  const _EmptyPrompt({
    required this.tags,
    required this.onTagTap,
    required this.history,
    required this.onHistoryTap,
    required this.onRemoveHistory,
    required this.onClearHistory,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          if (history.isEmpty) ...[
            const Text('🍔', style: TextStyle(fontSize: 64)),
            const SizedBox(height: 16),
            Text(
              'キーワードを入力して\nお好みのバーガーを探してみよう！',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: cs.onSurfaceVariant,
                    height: 1.6,
                  ),
            ),
            const SizedBox(height: 24),
          ] else ...[
            // 履歴があるときは先頭に出す
            Align(
              alignment: Alignment.centerLeft,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '🕘 最近の検索',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: onClearHistory,
                    icon: const Icon(Icons.delete_outline_rounded, size: 16),
                    label: const Text('すべて消す'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: history
                  .map(
                    (q) => Semantics(
                      identifier: 'search_history_$q',
                      button: true,
                      child: InputChip(
                        label: Text(q),
                        backgroundColor: cs.surfaceContainerHighest,
                        onPressed: () => onHistoryTap(q),
                        // × アイコンでこの履歴だけ削除
                        onDeleted: () => onRemoveHistory(q),
                        deleteIconColor: cs.onSurfaceVariant,
                      ),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 24),
          ],
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '🏷 タグから探す',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tags
                .map(
                  (tag) => Semantics(
                    identifier: 'search_suggestion_$tag',
                    button: true,
                    child: ActionChip(
                      label: Text(tag),
                      backgroundColor: cs.surfaceContainerHighest,
                      onPressed: () => onTagTap(tag),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }
}

class _NoResults extends StatelessWidget {
  final String query;

  const _NoResults({required this.query});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('😢', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 16),
          Text(
            '"$query" の検索結果がありません',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            '別のキーワードで試してみてください',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorView({required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text('😅', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 16),
            Text(
              '検索に失敗しました',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('再試行'),
            ),
          ],
        ),
      ),
    );
  }
}
