import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/constants/app_keys.dart';
import '../../../core/theme/app_theme.dart';
import 'package:intl/intl.dart';
import '../../../data/models/cart_item.dart';
import '../../../data/models/pickup_slot.dart';
import '../../../viewmodels/cart_viewmodel.dart';
import '../../../viewmodels/order_viewmodel.dart';
import '../../../viewmodels/pickup_slot_viewmodel.dart';
import '../../widgets/burger_image.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cartState = ref.watch(cartViewModelProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: cartState.isEmpty
            ? const _EmptyCart()
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '🛒 カート',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        TextButton.icon(
                          key: AppKeys.cartClearAllButton,
                          onPressed: () => _confirmClear(context, ref),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: cs.onSurfaceVariant,
                          ),
                          label: Text(
                            'すべて削除',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: RefreshIndicator(
                      color: AppColors.primary,
                      // サーバー側で別端末がカートを更新したケース (multi-device
                      // 永続化) で手動で引っ張って最新を取る。pickup-slots も
                      // 同時に再取得して満枠の反映を同期させる。
                      onRefresh: () => Future.wait([
                        ref.read(cartViewModelProvider.notifier).loadCart(),
                        ref
                            .read(pickupSlotViewModelProvider.notifier)
                            .refresh(),
                      ]),
                      child: ListView(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        // 空 cart から下に引っ張る時は _EmptyCart に行くので、
                        // ここは items > 0 前提。physics で確実にスクロール開始
                        // (contents が少ない時も pull-to-refresh 可能に)。
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          for (int i = 0; i < cartState.items.length; i++) ...[
                            _CartItemCard(item: cartState.items[i]),
                            if (i != cartState.items.length - 1)
                              const SizedBox(height: 12),
                          ],
                          const SizedBox(height: 16),
                          const _PickupSlotSection(),
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                  _OrderSummary(cartState: cartState),
                ],
              ),
      ),
    );
  }

  Future<void> _confirmClear(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('カートをクリア'),
        content: const Text('カートの商品をすべて削除しますか？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('キャンセル'),
          ),
          ElevatedButton(
            key: AppKeys.cartClearConfirmButton,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('削除する'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      await ref.read(cartViewModelProvider.notifier).clearCart();
    }
  }
}

class _CartItemCard extends ConsumerWidget {
  final CartItem item;

  const _CartItemCard({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: BurgerImage(
              imageUrl: item.burgerImageUrl,
              width: 72,
              height: 72,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.burgerName,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontSize: 14,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.options.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.options.map((o) => o.name).join(' / '),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: 4),
                Text(
                  '¥${(item.burgerPrice + item.optionsDelta).toInt()} × ${item.quantity}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '¥${item.subtotal.toInt()}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              _QuantityControl(item: item),
            ],
          ),
        ],
      ),
    );
  }
}

class _QuantityControl extends ConsumerWidget {
  final CartItem item;

  const _QuantityControl({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: cs.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            identifier: 'cart_item_${item.burgerId}_qty_dec',
            button: true,
            child: GestureDetector(
              key: AppKeys.cartItemDecrement(item.burgerId),
              onTap: () {
                if (item.quantity > 1) {
                  ref
                      .read(cartViewModelProvider.notifier)
                      .updateQuantity(item.id, item.quantity - 1);
                } else {
                  ref
                      .read(cartViewModelProvider.notifier)
                      .removeFromCart(item.id);
                }
              },
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  item.quantity > 1
                      ? Icons.remove_rounded
                      : Icons.delete_rounded,
                  size: 16,
                  color: item.quantity > 1 ? cs.onSurface : AppColors.error,
                ),
              ),
            ),
          ),
          Text(
            '${item.quantity}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Semantics(
            identifier: 'cart_item_${item.burgerId}_qty_inc',
            button: true,
            child: GestureDetector(
              key: AppKeys.cartItemIncrement(item.burgerId),
              onTap: () {
                ref
                    .read(cartViewModelProvider.notifier)
                    .updateQuantity(item.id, item.quantity + 1);
              },
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Icon(
                  Icons.add_rounded,
                  size: 16,
                  color: cs.onSurface,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderSummary extends ConsumerWidget {
  final CartState cartState;

  const _OrderSummary({required this.cartState});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).padding.bottom + 16,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        children: [
          _SummaryRow(
            label: '小計',
            value: '¥${cartState.subtotal.toInt()}',
          ),
          const SizedBox(height: 4),
          _SummaryRow(
            label: '消費税 (10%)',
            value: '¥${cartState.tax.toInt()}',
          ),
          const Divider(height: 16),
          _SummaryRow(
            label: '合計',
            value: '¥${cartState.total.toInt()}',
            isTotal: true,
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton.icon(
              key: AppKeys.cartSubmitOrderButton,
              onPressed: cartState.isLoading
                  ? null
                  : () => _placeOrder(context, ref),
              icon: cartState.isLoading
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.restaurant_menu_rounded),
              label: Text(
                cartState.isLoading ? '処理中...' : '注文する (¥${cartState.total.toInt()})',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _placeOrder(BuildContext context, WidgetRef ref) async {
    final cartVM = ref.read(cartViewModelProvider.notifier);
    final orderVM = ref.read(orderViewModelProvider.notifier);
    final items = ref.read(cartViewModelProvider).items;
    final pickupAt = ref
        .read(pickupSlotViewModelProvider)
        .value
        ?.selectedStartAt
        ?.toIso8601String();

    final order = await orderVM.createOrder(items, pickupAt: pickupAt);
    if (order == null) {
      if (!context.mounted) return;
      final err = ref.read(orderViewModelProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? '注文に失敗しました'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
      return;
    }

    await cartVM.clearCart();

    if (context.mounted) {
      context.go('/order-complete/${order.id}');
    }
  }
}

/// 受け取り時刻の選択セクション。/pickup-slots を 15 分刻みで横スクロール表示。
/// 選択は pickupSlotViewModelProvider のステートで管理し、注文確定時に pickupAt
/// として Order 作成 API に渡す。
class _PickupSlotSection extends ConsumerWidget {
  const _PickupSlotSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncState = ref.watch(pickupSlotViewModelProvider);
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '⏰ 受け取り時刻',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const Spacer(),
              IconButton(
                tooltip: '再取得',
                onPressed: () => ref
                    .read(pickupSlotViewModelProvider.notifier)
                    .refresh(),
                icon: Icon(
                  Icons.refresh_rounded,
                  size: 18,
                  color: cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          asyncState.when(
            loading: () => const SizedBox(
              height: 44,
              child: Center(
                child: SizedBox(
                  height: 18,
                  width: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
            error: (e, _) => Text(
              '時刻を取得できませんでした',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: AppColors.error,
                  ),
            ),
            data: (state) {
              if (state.day.closed) {
                return Text(
                  state.day.closedReason ?? '本日は営業しておりません',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                );
              }
              if (!state.day.hasAvailable) {
                return Text(
                  '本日は予約枠に空きがありません',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                );
              }
              return SizedBox(
                height: 44,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: state.day.slots.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, i) {
                    final slot = state.day.slots[i];
                    final isSelected = slot.startAt == state.selectedStartAt;
                    return _SlotChip(
                      slot: slot,
                      isSelected: isSelected,
                      onTap: () => ref
                          .read(pickupSlotViewModelProvider.notifier)
                          .select(slot.startAt),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _SlotChip extends StatelessWidget {
  final PickupSlot slot;
  final bool isSelected;
  final VoidCallback onTap;

  const _SlotChip({
    required this.slot,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final disabled = !slot.available;
    final label = DateFormat('HH:mm').format(slot.startAt.toLocal());
    final lowStock =
        slot.available && slot.remaining != null && slot.remaining! <= 1;
    return Semantics(
      identifier: 'pickup_slot_$label',
      button: true,
      selected: isSelected,
      enabled: !disabled,
      label: '$label ${disabled ? "満枠" : "予約"}',
      child: GestureDetector(
        onTap: disabled ? null : onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: disabled
                ? cs.surfaceContainerHighest
                : (isSelected ? AppColors.primary : cs.surface),
            borderRadius: BorderRadius.circular(100),
            border: Border.all(
              color: isSelected ? AppColors.primary : cs.outlineVariant,
              width: 1.5,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: disabled
                          ? cs.onSurfaceVariant
                          : (isSelected ? Colors.white : cs.onSurface),
                      fontWeight: FontWeight.w700,
                      decoration:
                          disabled ? TextDecoration.lineThrough : null,
                    ),
              ),
              if (lowStock) ...[
                const SizedBox(width: 6),
                Text(
                  '残${slot.remaining}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: isSelected ? Colors.white : AppColors.warning,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ],
              if (disabled) ...[
                const SizedBox(width: 6),
                Text(
                  '満',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isTotal;

  const _SummaryRow({
    required this.label,
    required this.value,
    this.isTotal = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: isTotal
              ? Theme.of(context).textTheme.titleMedium
              : Theme.of(context).textTheme.bodyMedium,
        ),
        Text(
          value,
          style: isTotal
              ? Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w800,
                )
              : Theme.of(context).textTheme.bodyMedium,
        ),
      ],
    );
  }
}

class _EmptyCart extends StatelessWidget {
  const _EmptyCart();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text('🛒', style: TextStyle(fontSize: 64)),
          const SizedBox(height: 16),
          Text(
            'カートは空です',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'ホームからお気に入りのバーガーを\nカートに追加してください',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            onPressed: () => context.go('/home'),
            icon: const Icon(Icons.home_rounded),
            label: const Text('メニューを見る'),
          ),
        ],
      ),
    );
  }
}
