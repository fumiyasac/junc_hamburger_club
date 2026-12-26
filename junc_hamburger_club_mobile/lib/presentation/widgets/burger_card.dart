import 'package:material_ui/material_ui.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/burger.dart';
import 'burger_image.dart';

/// 2 列グリッド用のバーガーカード (Web のデザインと揃えたコンパクト版)。
///
/// Web (`junc_hamburger_club_webfront`) の TOP/メニュー画面と同構成:
///   - 画像 (4:3)
///   - 左上に「人気」バッジ (isPopular のとき)
///   - コンテンツ領域: 名前 → 下段に 「¥価格」 と 「⭐ レーティング」
///
/// 旧実装ではタグ chip row / + ボタン / 大きいレーティング行が入って
/// childAspectRatio: 0.75 の枠に収まらず `BOTTOM OVERFLOWED` が
/// 連発していた。tap → 詳細 → カート追加の導線は既存のまま温存。
class BurgerCard extends StatelessWidget {
  final Burger burger;
  final VoidCallback? onTap;

  /// Deprecated: 旧 BurgerCardShimmer との互換のため残置。本カードでは
  /// レーティングが必須要素 (常に表示) なので実質無視される。
  final bool showRating;

  /// Deprecated: 旧 API 互換。本カードは + ボタンを廃止。カートへの追加は
  /// `onTap` → 詳細画面の「カートに入れる」経由で行う。
  final VoidCallback? onAddToCart;

  const BurgerCard({
    super.key,
    required this.burger,
    this.onTap,
    this.showRating = true,
    this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'burger_card_${burger.id}',
      label: burger.name,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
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
              _CardImage(burger: burger),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      burger.name,
                      style:
                          Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            '¥${burger.price.toInt()}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        _CompactRating(
                          rating: burger.rating,
                          reviewCount: burger.reviewCount,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardImage extends StatelessWidget {
  final Burger burger;

  const _CardImage({required this.burger});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: Stack(
          children: [
            Positioned.fill(
              child: BurgerImage(
                imageUrl: burger.imageUrl,
                placeholderFontSize: 44,
              ),
            ),
            if (burger.isPopular)
              const Positioned(
                top: 8,
                left: 8,
                child: _PopularBadge(),
              ),
          ],
        ),
      ),
    );
  }
}

class _PopularBadge extends StatelessWidget {
  const _PopularBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(999),
      ),
      child: const Text(
        '人気',
        style: TextStyle(
          color: Colors.white,
          fontSize: 10,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}

class _CompactRating extends StatelessWidget {
  final double rating;
  final int reviewCount;

  const _CompactRating({required this.rating, required this.reviewCount});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, color: AppColors.secondary, size: 14),
        const SizedBox(width: 2),
        Text(
          rating.toStringAsFixed(1),
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(width: 2),
        Text(
          '($reviewCount)',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            fontSize: 10,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

/// 人気バーガー横スクロール用のカード (ホーム画面上部で使用)。
/// デザイン方針は BurgerCard と揃える (画像 + 人気バッジ + 名前 + 価格 ⭐)。
class BurgerCardHorizontal extends StatelessWidget {
  final Burger burger;
  final VoidCallback? onTap;

  /// Deprecated: 旧 API 互換。本カードは + ボタンを廃止。
  final VoidCallback? onAddToCart;

  const BurgerCardHorizontal({
    super.key,
    required this.burger,
    this.onTap,
    this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'burger_card_${burger.id}',
      label: burger.name,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 180,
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
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: Stack(
                    children: [
                      Positioned.fill(
                        child: BurgerImage(
                          imageUrl: burger.imageUrl,
                          placeholderFontSize: 36,
                        ),
                      ),
                      if (burger.isPopular)
                        const Positioned(
                          top: 8,
                          left: 8,
                          child: _PopularBadge(),
                        ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      burger.name,
                      style:
                          Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            '¥${burger.price.toInt()}',
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ),
                        _CompactRating(
                          rating: burger.rating,
                          reviewCount: burger.reviewCount,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
