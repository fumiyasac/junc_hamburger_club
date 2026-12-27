import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/burger.dart';
import '../../../data/models/category.dart';
import '../../../viewmodels/cart_viewmodel.dart';
import '../../../viewmodels/search_viewmodel.dart';
import '../../widgets/burger_card.dart';
import '../../widgets/shimmer_loading.dart';

/// 検索 + 閲覧画面。
///
/// - 入力があるとき: `GET /burgers?q=...` の結果を 2 列 grid 表示
/// - 入力が無いとき: カテゴリ chip で絞り込みつつ `GET /burgers` (または
///   `GET /burgers?categoryId=:id`) で全商品を 2 列 grid 表示 (= Web の
///   `/menu` ページ相当)。履歴 + タグサジェストも併せて提示
/// - 配色・セクション見出し・カードはホームと統一
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _searchController = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;

  static const _debounceDuration = Duration(milliseconds: 400);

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
  }

  void _showAddedSnackbar(BuildContext context, String name) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$name をカートに追加しました 🛒'),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _showErrorSnackbar(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(searchViewModelProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // ─── ヘッダー + 検索バー (ホームと同じ paddings) ───
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
              child: RichText(
                text: TextSpan(
                  style: Theme.of(context).textTheme.titleLarge,
                  children: const [
                    TextSpan(text: '🔍 '),
                    TextSpan(text: 'メニューを探す'),
                  ],
                ),
              ),
            ),
            Padding(
              // ホームのブランドヘッダー → 最初のセクションまでの gap (20) に
              // 揃える: 入力下 16 + セクションヘッダー上 0 = 近い余白感に
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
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
                      color: cs.onSurface.withValues(alpha: 0.45),
                    ),
                    suffixIcon: state.hasQuery
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              color: cs.onSurface.withValues(alpha: 0.6),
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
              child: _Body(
                state: state,
                onSuggestionTap: _applySuggestion,
                onRetry: () => ref
                    .read(searchViewModelProvider.notifier)
                    .search(state.query),
                onRemoveHistory: (q) => ref
                    .read(searchViewModelProvider.notifier)
                    .removeFromHistory(q),
                onClearHistory: () => ref
                    .read(searchViewModelProvider.notifier)
                    .clearHistory(),
                onSelectCategory: (id) => ref
                    .read(searchViewModelProvider.notifier)
                    .selectCategory(id),
                onBurgerTap: (id) => context.push('/burger/$id'),
                onAddToCart: (burger) async {
                  final ok = await ref
                      .read(cartViewModelProvider.notifier)
                      .addToCart(burger, 1);
                  if (!context.mounted) return;
                  if (ok) {
                    _showAddedSnackbar(context, burger.name);
                  } else {
                    _showErrorSnackbar(
                      context,
                      ref.read(cartViewModelProvider).error ??
                          'カートへの追加に失敗しました',
                    );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Body extends StatelessWidget {
  final SearchState state;
  final ValueChanged<String> onSuggestionTap;
  final VoidCallback onRetry;
  final ValueChanged<String> onRemoveHistory;
  final VoidCallback onClearHistory;
  final ValueChanged<String?> onSelectCategory;
  final ValueChanged<String> onBurgerTap;
  final ValueChanged<Burger> onAddToCart;

  const _Body({
    required this.state,
    required this.onSuggestionTap,
    required this.onRetry,
    required this.onRemoveHistory,
    required this.onClearHistory,
    required this.onSelectCategory,
    required this.onBurgerTap,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    // ─── 検索モード (query あり) ───
    if (state.hasQuery) {
      if (state.isLoading) return const _ResultsShimmer();
      if (state.error != null) {
        return _ErrorView(message: state.error!, onRetry: onRetry);
      }
      if (!state.hasResults) return _NoResults(query: state.query);
      return _ResultsGrid(
        headerText: '"${state.query}" の検索結果 ${state.results.length}件',
        burgers: state.results,
        onBurgerTap: onBurgerTap,
        onAddToCart: onAddToCart,
      );
    }

    // ─── 閲覧モード (query なし) ───
    return CustomScrollView(
      slivers: [
        if (state.history.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _HistorySection(
              history: state.history,
              onTap: onSuggestionTap,
              onRemove: onRemoveHistory,
              onClear: onClearHistory,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
        if (state.topTags.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: _SuggestionSection(
              tags: state.topTags,
              onTap: onSuggestionTap,
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ],
        SliverToBoxAdapter(
          child: _CategoryChipRow(
            categories: state.categories,
            selectedId: state.selectedCategoryId,
            onSelect: onSelectCategory,
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        if (state.isBrowseLoading)
          const SliverToBoxAdapter(child: _ResultsShimmer())
        else if (state.browseBurgers.isEmpty)
          const SliverToBoxAdapter(child: _EmptyCategoryView())
        else ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Text(
                '全 ${state.browseBurgers.length} 品',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 0.75,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) {
                  final burger = state.browseBurgers[i];
                  return BurgerCard(
                    burger: burger,
                    onTap: () => onBurgerTap(burger.id),
                  );
                },
                childCount: state.browseBurgers.length,
              ),
            ),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

/// セクション見出し。ホームの `home_screen.dart._SectionHeader` と同じ
/// paddings / titleMedium に揃える。
class _SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const _SectionHeader({required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, trailing != null ? 8 : 20, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  final List<String> history;
  final ValueChanged<String> onTap;
  final ValueChanged<String> onRemove;
  final VoidCallback onClear;

  const _HistorySection({
    required this.history,
    required this.onTap,
    required this.onRemove,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _SectionHeader(
          title: '🕘 最近の検索',
          trailing: TextButton.icon(
            onPressed: onClear,
            icon: const Icon(Icons.delete_outline_rounded, size: 16),
            label: const Text('すべて消す'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: history
                .map(
                  (q) => _HistoryChip(
                    label: q,
                    onTap: () => onTap(q),
                    onRemove: () => onRemove(q),
                  ),
                )
                .toList(),
          ),
        ),
      ],
    );
  }
}

/// 最近の検索 pill。InputChip の `backgroundColor: surface` だと
/// scaffold 背景 (`#FFF8F8`) と区別が付かず「真っ白な chip」に見えるため、
/// `surfaceContainerHighest` + outlineVariant border の明示的な pill として
/// 自前で組む。右端に × で該当履歴を 1 件削除。
class _HistoryChip extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  const _HistoryChip({
    required this.label,
    required this.onTap,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'search_history_$label',
      button: true,
      child: Material(
        color: cs.surfaceContainerHighest,
        shape: StadiumBorder(side: BorderSide(color: cs.outlineVariant)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 7, 6, 7),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.history_rounded,
                  size: 14,
                  color: cs.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    color: cs.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(width: 4),
                // × を Tooltip 付きの小さい IconButton で (タップ範囲 24x24)
                Semantics(
                  identifier: 'search_history_${label}_remove',
                  button: true,
                  label: '履歴から削除',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: onRemove,
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SuggestionSection extends StatelessWidget {
  final List<String> tags;
  final ValueChanged<String> onTap;

  const _SuggestionSection({required this.tags, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const _SectionHeader(title: '🏷 タグから探す'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: tags.map((t) => _SuggestionChip(label: t, onTap: onTap)).toList(),
          ),
        ),
      ],
    );
  }
}

/// サジェストタグ用の pill。ホームの NewsCard._CategoryPill と同じ
/// 配色 (primaryLight 透過 0.25 + primaryDark 文字 + w800) に揃える。
class _SuggestionChip extends StatelessWidget {
  final String label;
  final ValueChanged<String> onTap;

  const _SuggestionChip({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'search_suggestion_$label',
      button: true,
      child: GestureDetector(
        onTap: () => onTap(label),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: AppColors.primaryLight.withValues(alpha: 0.25),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: cs.brightness == Brightness.dark
                  ? AppColors.primaryLight
                  : AppColors.primaryDark,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryChipRow extends StatelessWidget {
  final List<BurgerCategory> categories;
  final String? selectedId;
  final ValueChanged<String?> onSelect;

  const _CategoryChipRow({
    required this.categories,
    required this.selectedId,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const _SectionHeader(title: '📋 カテゴリから選ぶ'),
        SizedBox(
          height: 44,
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            itemCount: categories.length + 1,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              if (i == 0) {
                return _CategoryPill(
                  label: 'すべて',
                  emoji: '🍔',
                  isSelected: selectedId == null,
                  onTap: () => onSelect(null),
                );
              }
              final cat = categories[i - 1];
              return _CategoryPill(
                label: cat.name,
                emoji: cat.emoji,
                isSelected: cat.id == selectedId,
                onTap: () => onSelect(cat.id),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final String label;
  final String emoji;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryPill({
    required this.label,
    required this.emoji,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'search_category_${label}_chip',
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primary : cs.surface,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isSelected ? AppColors.primary : cs.outlineVariant,
              width: 1.5,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.primary.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(emoji, style: const TextStyle(fontSize: 14)),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? cs.onPrimary : cs.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultsGrid extends StatelessWidget {
  final String headerText;
  final List<Burger> burgers;
  final ValueChanged<String> onBurgerTap;
  final ValueChanged<Burger> onAddToCart;

  const _ResultsGrid({
    required this.headerText,
    required this.burgers,
    required this.onBurgerTap,
    required this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
            child: Text(
              headerText,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.75,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, i) {
                final burger = burgers[i];
                return BurgerCard(
                  burger: burger,
                  onTap: () => onBurgerTap(burger.id),
                );
              },
              childCount: burgers.length,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ],
    );
  }
}

class _ResultsShimmer extends StatelessWidget {
  const _ResultsShimmer();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(20),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.75,
        children: List.generate(4, (_) => const BurgerCardShimmer()),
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

class _EmptyCategoryView extends StatelessWidget {
  const _EmptyCategoryView();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      child: Column(
        children: [
          const Text('🍽', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 8),
          Text(
            'このカテゴリの商品はまだありません',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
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
