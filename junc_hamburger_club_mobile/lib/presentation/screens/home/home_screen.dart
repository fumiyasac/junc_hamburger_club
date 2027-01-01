import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_keys.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/news.dart';
import '../../../viewmodels/home_viewmodel.dart';
import '../../../viewmodels/order_viewmodel.dart';
import '../../widgets/burger_card.dart';
import '../../widgets/shimmer_loading.dart';

/// TOP ページ。表示する情報は **user-api の以下のエンドポイントのみ**:
///   - GET /burgers?popular=true → 人気バーガー (= メニュー枠)
///   - GET /news?limit=3          → 最新お知らせ
///
/// Web (`junc_hamburger_club_webfront` の `(public)/page.tsx`) のトップと揃え、
/// モバイル独自だったカテゴリ chip / カテゴリ別グリッド / 挨拶ヘッダー /
/// インライン検索バー / 進行中注文バナーは全て取り除いた。注文中状態は
/// ボトムナビの「オーダー」タブ経由で確認する。
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // ホーム起動時にも進行中注文を更新しておく (他タブで参照するため、
    // ホーム自身はバナー表示しないがキャッシュだけ暖める)。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(orderViewModelProvider.notifier).loadCurrentOrder();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(orderViewModelProvider.notifier).loadCurrentOrder();
    }
  }

  @override
  Widget build(BuildContext context) {
    final homeState = ref.watch(homeViewModelProvider);

    return Scaffold(
      body: SafeArea(
        child: homeState.when(
          loading: () => const _HomeShimmer(),
          error: (err, _) => Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('😅', style: TextStyle(fontSize: 48)),
                const SizedBox(height: 16),
                Text(
                  '読み込みに失敗しました',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                ElevatedButton(
                  onPressed: () =>
                      ref.read(homeViewModelProvider.notifier).refresh(),
                  child: const Text('再試行'),
                ),
              ],
            ),
          ),
          data: (state) => RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () =>
                ref.read(homeViewModelProvider.notifier).refresh(),
            child: CustomScrollView(
              slivers: [
                const SliverToBoxAdapter(child: _BrandHeader()),
                SliverToBoxAdapter(
                  child: _SectionHeader(
                    title: '🔥 メニュー',
                    onSeeAll: () => context.go('/search'),
                  ),
                ),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.75,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) {
                        final burger = state.popularBurgers[i];
                        return BurgerCard(
                          key: AppKeys.burgerCard(burger.id),
                          burger: burger,
                          onTap: () => context.push('/burger/${burger.id}'),
                        );
                      },
                      childCount: state.popularBurgers.length,
                    ),
                  ),
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
                const SliverToBoxAdapter(
                  child: _SectionHeader(title: '📰 お知らせ'),
                ),
                if (state.latestNews.isEmpty)
                  const SliverToBoxAdapter(child: _EmptyNewsView())
                else
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final news = state.latestNews[i];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: NewsCard(
                              news: news,
                              onTap: () => context.push('/news/${news.id}'),
                            ),
                          );
                        },
                        childCount: state.latestNews.length,
                      ),
                    ),
                  ),
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BrandHeader extends StatelessWidget {
  const _BrandHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.titleLarge,
          children: const [
            TextSpan(text: 'JUNC '),
            TextSpan(text: '🍔', style: TextStyle(fontSize: 22)),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final VoidCallback? onSeeAll;

  const _SectionHeader({required this.title, this.onSeeAll});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          if (onSeeAll != null)
            TextButton(
              onPressed: onSeeAll,
              child: const Text('すべて見る'),
            ),
        ],
      ),
    );
  }
}

/// お知らせカード。1 件 = `/api/v1/news` 一覧レスポンスの要素と 1:1。
/// タップで `/news/:id` 詳細画面に遷移する (onTap は省略可)。
class NewsCard extends StatelessWidget {
  final News news;
  final VoidCallback? onTap;

  const NewsCard({super.key, required this.news, this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'news_card_${news.id}',
      label: news.title,
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: cs.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
              color: AppColors.cardShadow,
              blurRadius: 10,
              offset: Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                _CategoryPill(category: news.category),
                const SizedBox(width: 8),
                Text(
                  _formatDate(news.publishedAt),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              news.title,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4),
            Text(
              news.excerpt,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
      ),
    );
  }

  static String _formatDate(DateTime dt) {
    final l = dt.toLocal();
    return '${l.year}/${l.month.toString().padLeft(2, '0')}/${l.day.toString().padLeft(2, '0')}';
  }
}

class _CategoryPill extends StatelessWidget {
  final NewsCategory category;

  const _CategoryPill({required this.category});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primaryLight.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${category.emoji} ${category.label}',
        style: const TextStyle(
          color: AppColors.primaryDark,
          fontSize: 11,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _EmptyNewsView extends StatelessWidget {
  const _EmptyNewsView();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Column(
        children: [
          const Text('📭', style: TextStyle(fontSize: 36)),
          const SizedBox(height: 6),
          Text(
            '現在お知らせはありません',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _HomeShimmer extends StatelessWidget {
  const _HomeShimmer();

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ShimmerBox(width: 120, height: 24),
          const SizedBox(height: 24),
          const ShimmerBox(width: 140, height: 20),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.75,
            children: List.generate(4, (_) => const BurgerCardShimmer()),
          ),
          const SizedBox(height: 24),
          const ShimmerBox(width: 120, height: 20),
          const SizedBox(height: 12),
          ...List.generate(
            3,
            (_) => const Padding(
              padding: EdgeInsets.only(bottom: 12),
              child: ShimmerBox(width: double.infinity, height: 92),
            ),
          ),
        ],
      ),
    );
  }
}
