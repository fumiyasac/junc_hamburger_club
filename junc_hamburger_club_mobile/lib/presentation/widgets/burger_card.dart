import 'package:material_ui/material_ui.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/burger.dart';
import 'burger_image.dart';

class BurgerCard extends StatelessWidget {
  final Burger burger;
  final VoidCallback? onTap;
  final VoidCallback? onAddToCart;
  final bool showRating;

  const BurgerCard({
    super.key,
    required this.burger,
    this.onTap,
    this.onAddToCart,
    this.showRating = true,
  });

  @override
  Widget build(BuildContext context) {
    // Semantics: burger_card_<id>. iOS XCUITest から name でも id でも
    // 発見できるよう label に burger.name を載せる。Maestro では
    // `tapOn: id: burger_card_1` または `tapOn: "JUNCクラシックバーガー"`
    // のどちらでも動く。
    return Semantics(
      identifier: 'burger_card_${burger.id}',
      label: burger.name,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: const [
              BoxShadow(
                color: AppColors.cardShadow,
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _BurgerImage(burger: burger),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TagRow(tags: burger.tags),
                    const SizedBox(height: 4),
                    Text(
                      burger.name,
                      style: Theme.of(context).textTheme.titleSmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (showRating) ...[
                      const SizedBox(height: 4),
                      _RatingRow(burger: burger),
                    ],
                    const SizedBox(height: 8),
                    _PriceRow(
                      burger: burger,
                      onAddToCart: onAddToCart,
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

class _BurgerImage extends StatelessWidget {
  final Burger burger;

  const _BurgerImage({required this.burger});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      child: AspectRatio(
        aspectRatio: 4 / 3,
        child: BurgerImage(
          imageUrl: burger.imageUrl,
          placeholderFontSize: 48,
        ),
      ),
    );
  }
}

class _TagRow extends StatelessWidget {
  final List<String> tags;

  const _TagRow({required this.tags});

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 4,
      children: tags
          .take(2)
          .map(
            (tag) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                tag,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w700,
                  fontSize: 10,
                ),
              ),
            ),
          )
          .toList(),
    );
  }
}

class _RatingRow extends StatelessWidget {
  final Burger burger;

  const _RatingRow({required this.burger});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        // flutter_rating_bar v5: RatingBarIndicator は deprecated。
        // itemBuilder を使う場合は RatingBar.builder を明示、
        // onRatingUpdate: null で読取専用。
        RatingBar.builder(
          rating: burger.rating,
          onRatingUpdate: null,
          itemBuilder: (context, _) =>
              const Icon(Icons.star_rounded, color: AppColors.secondary),
          itemCount: 5,
          itemSize: 14,
        ),
        const SizedBox(width: 4),
        Text(
          '${burger.rating.toStringAsFixed(1)} (${burger.reviewCount})',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _PriceRow extends StatelessWidget {
  final Burger burger;
  final VoidCallback? onAddToCart;

  const _PriceRow({required this.burger, this.onAddToCart});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          '¥${burger.price.toInt()}',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            color: AppColors.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (onAddToCart != null)
          GestureDetector(
            onTap: onAddToCart,
            child: Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                color: AppColors.primary,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
          ),
      ],
    );
  }
}

class BurgerCardHorizontal extends StatelessWidget {
  final Burger burger;
  final VoidCallback? onTap;
  final VoidCallback? onAddToCart;

  const BurgerCardHorizontal({
    super.key,
    required this.burger,
    this.onTap,
    this.onAddToCart,
  });

  @override
  Widget build(BuildContext context) {
    // 横並びの BurgerCard も同じ identifier 体系 (BurgerCard との差別化が
    // 必要になれば prefix を分ける)。
    return Semantics(
      identifier: 'burger_card_${burger.id}',
      label: burger.name,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 180,
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(20),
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
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: SizedBox(
                  height: 120,
                  width: double.infinity,
                  child: BurgerImage(
                    imageUrl: burger.imageUrl,
                    placeholderFontSize: 36,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      burger.name,
                      style:
                          Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontSize: 13,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '¥${burger.price.toInt()}',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        if (onAddToCart != null)
                          GestureDetector(
                            onTap: onAddToCart,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.add_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                            ),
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
