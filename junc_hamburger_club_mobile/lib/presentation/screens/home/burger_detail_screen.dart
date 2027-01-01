import 'package:material_ui/material_ui.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shimmer/shimmer.dart';
import '../../../core/constants/app_keys.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/burger.dart';
import '../../../data/models/burger_option.dart';
import '../../../providers/providers.dart';
import '../../../viewmodels/cart_viewmodel.dart';
import '../../widgets/burger_image.dart';

class BurgerDetailScreen extends ConsumerStatefulWidget {
  final String burgerId;

  const BurgerDetailScreen({super.key, required this.burgerId});

  @override
  ConsumerState<BurgerDetailScreen> createState() => _BurgerDetailScreenState();
}

class _BurgerDetailScreenState extends ConsumerState<BurgerDetailScreen> {
  int _quantity = 1;
  Burger? _burger;
  bool _isLoading = true;

  /// groupId → 選択中の optionId の集合。単一選択グループでも Set で表現し
  /// 統一的に扱う。初回ロード時に **必須グループの先頭** を自動選択する。
  final Map<String, Set<String>> _selected = {};

  @override
  void initState() {
    super.initState();
    _loadBurger();
  }

  Future<void> _loadBurger() async {
    final burger = await ref
        .read(burgerRepositoryProvider)
        .getBurgerById(widget.burgerId);
    if (mounted) {
      setState(() {
        _burger = burger;
        _isLoading = false;
        _initSelections(burger);
      });
    }
  }

  void _initSelections(Burger? burger) {
    if (burger == null) return;
    for (final group in burger.optionGroups) {
      if (group.isRequired && group.options.isNotEmpty) {
        final firstAvailable = group.options.firstWhere(
          (o) => o.isAvailable,
          orElse: () => group.options.first,
        );
        _selected[group.id] = {firstAvailable.id};
      } else {
        _selected[group.id] = <String>{};
      }
    }
  }

  void _toggleOption(OptionGroup group, OptionItem option) {
    if (!option.isAvailable) return;
    setState(() {
      final current = _selected[group.id] ?? <String>{};
      if (group.isSingleSelect) {
        _selected[group.id] = {option.id};
      } else if (current.contains(option.id)) {
        current.remove(option.id);
        _selected[group.id] = current;
      } else if (current.length < group.maxSelect) {
        current.add(option.id);
        _selected[group.id] = current;
      }
      // maxSelect を超える選択はトーストで通知 (現時点では無言 drop)
    });
  }

  /// 全グループで minSelect を満たしているかを検証。満たしていなければ
  /// 「カートに追加」ボタンを無効化する。
  bool get _isSelectionValid {
    if (_burger == null) return false;
    for (final group in _burger!.optionGroups) {
      final count = (_selected[group.id] ?? const {}).length;
      if (count < group.minSelect) return false;
    }
    return true;
  }

  /// 選択中オプションの priceDelta 合計 (1 個あたりの追加料金)。
  double get _optionsDelta {
    if (_burger == null) return 0;
    double delta = 0;
    for (final group in _burger!.optionGroups) {
      for (final id in _selected[group.id] ?? const <String>{}) {
        final option = group.options.firstWhere(
          (o) => o.id == id,
          orElse: () => const OptionItem(id: '', name: '', priceDelta: 0),
        );
        delta += option.priceDelta;
      }
    }
    return delta;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const _DetailShimmer();
    if (_burger == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('バーガーが見つかりません 😢')),
      );
    }

    final burger = _burger!;
    final inCart = ref.watch(
      cartViewModelProvider.select(
        (s) => s.items.any((i) => i.burgerId == burger.id),
      ),
    );

    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              _HeroAppBar(burger: burger),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _TagChips(tags: burger.tags),
                      const SizedBox(height: 8),
                      Text(
                        burger.name,
                        style: Theme.of(context).textTheme.displayMedium?.copyWith(
                          fontSize: 26,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _RatingRow(burger: burger),
                      const SizedBox(height: 12),
                      Text(
                        burger.description,
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          height: 1.6,
                        ),
                      ),
                      if (burger.calories != null) ...[
                        const SizedBox(height: 16),
                        _InfoRow(
                          icon: Icons.local_fire_department_rounded,
                          label: 'カロリー',
                          value: '${burger.calories} kcal',
                          color: AppColors.warning,
                        ),
                      ],
                      if (burger.optionGroups.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        ...burger.optionGroups.map(
                          (g) => _OptionGroupSection(
                            group: g,
                            selected: _selected[g.id] ?? const <String>{},
                            onToggle: (opt) => _toggleOption(g, opt),
                          ),
                        ),
                      ],
                      if (burger.ingredients.isNotEmpty) ...[
                        const SizedBox(height: 20),
                        Text(
                          '材料',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: burger.ingredients
                              .map(
                                (ing) => Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .surfaceContainerHighest,
                                    borderRadius: BorderRadius.circular(100),
                                  ),
                                  child: Text(
                                    ing,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                      const SizedBox(height: 120),
                    ],
                  ),
                ),
              ),
            ],
          ),
          _BottomBar(
            burger: burger,
            quantity: _quantity,
            inCart: inCart,
            optionsDelta: _optionsDelta,
            isEnabled: _isSelectionValid,
            onDecrement: () => setState(
              () => _quantity = (_quantity - 1).clamp(1, 99),
            ),
            onIncrement: () => setState(() => _quantity++),
            onAddToCart: () async {
              final optionIds = _selected.values
                  .expand((s) => s)
                  .toList(growable: false);
              final ok = await ref
                  .read(cartViewModelProvider.notifier)
                  .addToCart(
                    burger,
                    _quantity,
                    optionIds: optionIds.isEmpty ? null : optionIds,
                  );
              if (!context.mounted) return;
              final messenger = ScaffoldMessenger.of(context);
              if (ok) {
                messenger.showSnackBar(
                  SnackBar(
                    content: Text('${burger.name} × $_quantity をカートに追加しました 🛒'),
                    backgroundColor: AppColors.primary,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );
                context.pop();
              } else {
                // 失敗時は詳細画面に留まり、エラー文言だけ提示 (再試行可能)
                final err = ref.read(cartViewModelProvider).error;
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(err ?? 'カートへの追加に失敗しました'),
                    backgroundColor: AppColors.error,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                );
              }
            },
          ),
        ],
      ),
    );
  }
}

class _HeroAppBar extends StatelessWidget {
  final Burger burger;

  const _HeroAppBar({required this.burger});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return SliverAppBar(
      expandedHeight: 280,
      pinned: true,
      backgroundColor: cs.surface,
      leading: Padding(
        padding: const EdgeInsets.all(8),
        child: CircleAvatar(
          backgroundColor: Colors.white,
          child: IconButton(
            icon: const Icon(Icons.arrow_back_rounded, size: 20),
            color: cs.onSurface,
            onPressed: () => context.pop(),
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: BurgerImage(
          imageUrl: burger.imageUrl,
          placeholderFontSize: 80,
        ),
      ),
    );
  }
}

class _TagChips extends StatelessWidget {
  final List<String> tags;

  const _TagChips({required this.tags});

  @override
  Widget build(BuildContext context) {
    if (tags.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      children: tags
          .map(
            (tag) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Text(
                tag,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: AppColors.primaryDark,
                  fontWeight: FontWeight.w700,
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
        // onRatingUpdate: null で読取専用になる。
        RatingBar.builder(
          rating: burger.rating,
          onRatingUpdate: null,
          itemBuilder: (context, _) =>
              const Icon(Icons.star_rounded, color: AppColors.secondary),
          itemCount: 5,
          itemSize: 20,
        ),
        const SizedBox(width: 8),
        Text(
          burger.rating.toStringAsFixed(1),
          style: Theme.of(context).textTheme.titleSmall,
        ),
        const SizedBox(width: 4),
        Text(
          '(${burger.reviewCount}件のレビュー)',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color color;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18),
        const SizedBox(width: 6),
        Text(
          '$label: ',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Text(
          value,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

/// 1 つの OptionGroup を描画する。
/// - isSingleSelect (maxSelect=1): ラジオ風、常に 1 つだけ選択状態
/// - maxSelect>=2: チェック風、minSelect 以上 maxSelect 以下で選択
class _OptionGroupSection extends StatelessWidget {
  final OptionGroup group;
  final Set<String> selected;
  final void Function(OptionItem) onToggle;

  const _OptionGroupSection({
    required this.group,
    required this.selected,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final sortedOptions = [...group.options]
      ..sort((a, b) => a.displayOrder.compareTo(b.displayOrder));

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(group.name, style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(width: 8),
              if (group.isRequired)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    '必須',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppColors.primaryDark,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                )
              else
                Text(
                  '任意',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                ),
              const Spacer(),
              if (!group.isSingleSelect)
                Text(
                  '最大 ${group.maxSelect} 個',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          ...sortedOptions.map((opt) {
            final isSelected = selected.contains(opt.id);
            final disabled = !opt.isAvailable;
            return InkWell(
              onTap: disabled ? null : () => onToggle(opt),
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Icon(
                      group.isSingleSelect
                          ? (isSelected
                              ? Icons.radio_button_checked
                              : Icons.radio_button_unchecked)
                          : (isSelected
                              ? Icons.check_box_rounded
                              : Icons.check_box_outline_blank_rounded),
                      color: disabled
                          ? cs.outlineVariant
                          : (isSelected
                              ? AppColors.primary
                              : cs.onSurfaceVariant),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        opt.name,
                        style:
                            Theme.of(context).textTheme.bodyLarge?.copyWith(
                                  color: disabled
                                      ? cs.onSurfaceVariant
                                      : cs.onSurface,
                                  decoration: disabled
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                      ),
                    ),
                    if (opt.priceDelta != 0)
                      Text(
                        '${opt.priceDelta > 0 ? "+" : ""}¥${opt.priceDelta.toInt()}',
                        style:
                            Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: cs.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                      ),
                    if (disabled) ...[
                      const SizedBox(width: 8),
                      Text(
                        '売切',
                        style: Theme.of(context)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: AppColors.error),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final Burger burger;
  final int quantity;
  final bool inCart;
  final double optionsDelta;
  final bool isEnabled;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onAddToCart;

  const _BottomBar({
    required this.burger,
    required this.quantity,
    required this.inCart,
    required this.optionsDelta,
    required this.isEnabled,
    required this.onDecrement,
    required this.onIncrement,
    required this.onAddToCart,
  });

  int get _totalPrice =>
      ((burger.price + optionsDelta) * quantity).toInt();

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        padding: EdgeInsets.fromLTRB(
          20,
          16,
          20,
          MediaQuery.of(context).padding.bottom + 16,
        ),
        decoration: BoxDecoration(
          color: cs.surface,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.08),
              blurRadius: 20,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: cs.outlineVariant, width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  _QtyButton(
                    identifier: 'detail_qty_dec',
                    icon: Icons.remove_rounded,
                    onTap: onDecrement,
                  ),
                  SizedBox(
                    width: 36,
                    child: Text(
                      '$quantity',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  _QtyButton(
                    identifier: 'detail_qty_inc',
                    icon: Icons.add_rounded,
                    onTap: onIncrement,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ElevatedButton(
                key: AppKeys.burgerDetailAddToCartButton,
                onPressed: isEnabled ? onAddToCart : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      inCart ? AppColors.accent : AppColors.primary,
                  disabledBackgroundColor: cs.outlineVariant,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
                child: Text(
                  isEnabled
                      ? (inCart
                          ? '追加する ¥$_totalPrice'
                          : 'カートに入れる ¥$_totalPrice')
                      : '必須オプションを選択',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _QtyButton extends StatelessWidget {
  /// Maestro など自動テストから一意に特定するための Semantics identifier。
  final String identifier;
  final IconData icon;
  final VoidCallback onTap;

  const _QtyButton({
    required this.identifier,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: identifier,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Icon(
            icon,
            size: 20,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class _DetailShimmer extends StatelessWidget {
  const _DetailShimmer();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    // ダークモードでは grey[300]/[100] + white placeholder だと暗い背景上で
    // 浮いて見えるため ColorScheme 寄りの色に差し替える。
    final base = isDark ? Colors.grey[800]! : Colors.grey[300]!;
    final highlight = isDark ? Colors.grey[700]! : Colors.grey[100]!;
    final placeholder = isDark ? Colors.grey[850]! : Colors.white;
    return Scaffold(
      body: Shimmer.fromColors(
        baseColor: base,
        highlightColor: highlight,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(height: 280, color: placeholder),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 28,
                    width: double.infinity,
                    color: placeholder,
                  ),
                  const SizedBox(height: 8),
                  Container(height: 20, width: 200, color: placeholder),
                  const SizedBox(height: 16),
                  Container(
                    height: 16,
                    width: double.infinity,
                    color: placeholder,
                  ),
                  const SizedBox(height: 6),
                  Container(height: 16, width: 260, color: placeholder),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
