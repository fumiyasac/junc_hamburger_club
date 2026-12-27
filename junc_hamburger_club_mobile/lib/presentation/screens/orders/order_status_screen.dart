import 'dart:async';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/order.dart';
import '../../../viewmodels/order_viewmodel.dart';

class OrderStatusScreen extends ConsumerStatefulWidget {
  final String orderId;

  const OrderStatusScreen({super.key, required this.orderId});

  @override
  ConsumerState<OrderStatusScreen> createState() => _OrderStatusScreenState();
}

class _OrderStatusScreenState extends ConsumerState<OrderStatusScreen> {
  Timer? _pollTimer;
  Order? _order;

  /// ポーリング間隔。注文受理〜準備完了までの更新を追うのが目的で、
  /// rate limit 配慮から 5s → 15s に調整。完了/キャンセルに至ったら停止する。
  static const _pollInterval = Duration(seconds: 15);

  @override
  void initState() {
    super.initState();
    _loadOrder();
    _pollTimer = Timer.periodic(_pollInterval, (_) {
      final current = _order?.status;
      // 終端ステータスでは API を叩かない
      if (current == OrderStatus.completed ||
          current == OrderStatus.cancelled) {
        _pollTimer?.cancel();
        return;
      }
      _loadOrder();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _loadOrder() async {
    final order = await ref
        .read(orderViewModelProvider.notifier)
        .refreshOrderStatus(widget.orderId);
    if (mounted && order != null) {
      setState(() => _order = order);
    }
  }

  @override
  Widget build(BuildContext context) {
    final stateOrder = ref.watch(
      orderViewModelProvider.select((s) => s.currentOrder),
    );
    // 別注文の currentOrder が表示されないよう、widget.orderId と一致するもののみ fallback
    final displayOrder =
        _order ?? (stateOrder?.id == widget.orderId ? stateOrder : null);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          // push 経由で来た場合は pop、deep link 等で直接来てスタックが
          // 空の場合は /home にフォールバックする (無反応を防ぐ)。
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/home'),
        ),
        title: const Text('注文状況'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadOrder,
          ),
        ],
      ),
      body: displayOrder == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadOrder,
              color: AppColors.primary,
              child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _OrderHeader(order: displayOrder),
                    const SizedBox(height: 24),
                    _StatusStepper(status: displayOrder.status),
                    const SizedBox(height: 24),
                    _EstimatedTime(order: displayOrder),
                    const SizedBox(height: 24),
                    _OrderItems(order: displayOrder),
                    const SizedBox(height: 24),
                    _TotalSummary(order: displayOrder),
                    const SizedBox(height: 32),
                    if (displayOrder.status == OrderStatus.completed)
                      _CompletedActions()
                    else if (displayOrder.status != OrderStatus.cancelled)
                      _WaitingMessage(),
                    // `received` ステータスのみキャンセル可能 (user-api が
                    // 他ステータスは ORDER_NOT_CANCELLABLE を返すのに合わせる)。
                    if (displayOrder.status == OrderStatus.received) ...[
                      const SizedBox(height: 16),
                      _CancelOrderButton(
                        orderId: displayOrder.id,
                        onCancelled: (cancelled) =>
                            setState(() => _order = cancelled),
                      ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
    );
  }
}

class _OrderHeader extends StatelessWidget {
  final Order order;

  const _OrderHeader({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            order.status.emoji,
            style: const TextStyle(fontSize: 36),
          ),
          const SizedBox(height: 8),
          Text(
            order.orderNumber,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            order.status.label,
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.9),
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '注文 ${_fmt(order.createdAt)}',
            style: TextStyle(
              color: Colors.white.withValues(alpha: 0.7),
              fontSize: 13,
            ),
          ),
          if (order.pickupAt != null) ...[
            const SizedBox(height: 2),
            Text(
              '受け取り予定 ${_fmt(order.pickupAt!)}',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
          if (order.updatedAt != null &&
              order.updatedAt!.isAfter(order.createdAt)) ...[
            const SizedBox(height: 2),
            Text(
              '最終更新 ${_fmt(order.updatedAt!)}',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.7),
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _fmt(DateTime dt) =>
      DateFormat('MM/dd HH:mm').format(dt.toLocal());
}

class _StatusStepper extends StatelessWidget {
  final OrderStatus status;

  const _StatusStepper({required this.status});

  static const _steps = [
    (OrderStatus.received, '注文受付'),
    (OrderStatus.preparing, '調理中'),
    (OrderStatus.ready, '準備完了'),
    (OrderStatus.completed, '受け取り済み'),
  ];

  int get _currentIndex {
    for (int i = 0; i < _steps.length; i++) {
      if (_steps[i].$1 == status) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final currentIndex = _currentIndex;
    final cs = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('進行状況', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 20),
          ...List.generate(_steps.length, (i) {
            final (stepStatus, label) = _steps[i];
            final isCompleted = i <= currentIndex;
            final isActive = i == currentIndex;
            final isLast = i == _steps.length - 1;

            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Column(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: isCompleted
                            ? AppColors.primary
                            : cs.outlineVariant,
                        shape: BoxShape.circle,
                        boxShadow: isActive
                            ? [
                                BoxShadow(
                                  color: AppColors.primary.withValues(alpha: 0.4),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ]
                            : null,
                      ),
                      child: Center(
                        child: isCompleted
                            ? (isActive
                                ? Text(
                                    stepStatus.emoji,
                                    style: const TextStyle(fontSize: 16),
                                  )
                                : const Icon(
                                    Icons.check_rounded,
                                    color: Colors.white,
                                    size: 18,
                                  ))
                            : Text(
                                '${i + 1}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                      ),
                    ),
                    if (!isLast)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        width: 2,
                        height: 32,
                        color: i < currentIndex
                            ? AppColors.primary
                            : cs.outlineVariant,
                      ),
                  ],
                ),
                const SizedBox(width: 16),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight:
                              isActive ? FontWeight.w800 : FontWeight.w400,
                          color: isCompleted
                              ? cs.onSurface
                              : cs.onSurface.withValues(alpha: 0.45),
                        ),
                      ),
                      if (isActive)
                        Text(
                          '現在のステータス',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      SizedBox(height: isLast ? 0 : 24),
                    ],
                  ),
                ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _EstimatedTime extends StatelessWidget {
  final Order order;

  const _EstimatedTime({required this.order});

  @override
  Widget build(BuildContext context) {
    if (order.status == OrderStatus.completed ||
        order.status == OrderStatus.cancelled) {
      return const SizedBox.shrink();
    }

    // pickupAt (ユーザー選択) を最優先、無ければ estimatedReadyAt にフォールバック
    final target = order.pickupAt ?? order.estimatedReadyAt;
    if (target == null) return const SizedBox.shrink();

    final remaining = target.difference(DateTime.now());
    final label = order.pickupAt != null ? '受け取りまで' : '準備完了まで';

    final body = remaining.isNegative
        ? 'お越しください'
        : (remaining.inHours >= 1
            ? '約 ${remaining.inHours} 時間 ${remaining.inMinutes % 60} 分'
            : '約 ${remaining.inMinutes} 分');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.secondary.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: AppColors.secondary.withValues(alpha: 0.4),
          width: 1,
        ),
      ),
      child: Row(
        children: [
          const Text('⏱️', style: TextStyle(fontSize: 24)),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              Text(
                body,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _OrderItems extends StatelessWidget {
  final Order order;

  const _OrderItems({required this.order});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('注文内容', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          ...order.items.map(
            (item) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Center(
                      child: Text('🍔', style: TextStyle(fontSize: 18)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.burgerName,
                          style:
                              Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        // fat shape (/orders/:id) は options[] を、
                        // slim shape (/orders) は optionCount を表示する
                        if (item.options != null && item.options!.isNotEmpty)
                          Text(
                            item.options!.map((o) => o.optionName).join(' / '),
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        else if ((item.optionCount ?? 0) > 0)
                          Text(
                            'オプション ${item.optionCount} 個',
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                          ),
                        Text(
                          '× ${item.quantity}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '¥${item.subtotal.toInt()}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TotalSummary extends StatelessWidget {
  final Order order;

  const _TotalSummary({required this.order});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          _Row(
            label: '小計',
            value: '¥${order.subtotalAmount.toInt()}',
          ),
          _Row(label: '消費税', value: '¥${order.taxAmount.toInt()}'),
          const Divider(height: 16),
          _Row(
            label: '合計',
            value: '¥${order.totalAmount.toInt()}',
            isTotal: true,
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String label;
  final String value;
  final bool isTotal;

  const _Row({required this.label, required this.value, this.isTotal = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: isTotal
                ? Theme.of(context).textTheme.titleSmall
                : Theme.of(context).textTheme.bodyMedium,
          ),
          Text(
            value,
            style: isTotal
                ? Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  )
                : Theme.of(context).textTheme.bodyMedium,
          ),
        ],
      ),
    );
  }
}

class _CompletedActions extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.success.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Text('✅', style: TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Text(
                '受け取りが完了しました！\nまたのご利用をお待ちしています 🍔',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 54,
          child: ElevatedButton.icon(
            onPressed: () => context.go('/home'),
            icon: const Icon(Icons.home_rounded),
            label: const Text('ホームに戻る'),
          ),
        ),
      ],
    );
  }
}

class _WaitingMessage extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              '15秒ごとに自動更新されます',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 「注文をキャンセル」ボタン (受付中ステータスのみ表示される前提)。
/// タップ → 確認ダイアログ → キャンセル実行 → 成功 snackbar + onCancelled
/// コールバックで親へキャンセル後 Order を渡して画面を更新。
class _CancelOrderButton extends ConsumerStatefulWidget {
  final String orderId;
  final void Function(Order cancelled) onCancelled;

  const _CancelOrderButton({
    required this.orderId,
    required this.onCancelled,
  });

  @override
  ConsumerState<_CancelOrderButton> createState() =>
      _CancelOrderButtonState();
}

class _CancelOrderButtonState extends ConsumerState<_CancelOrderButton> {
  bool _submitting = false;

  Future<void> _confirmAndCancel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        title: const Text('注文をキャンセル'),
        content: const Text(
          'この注文をキャンセルしますか?\n受付中の間だけキャンセルできます。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('戻る'),
          ),
          Semantics(
            identifier: 'order_cancel_confirm_button',
            button: true,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error,
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('キャンセルする'),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _submitting = true);
    final cancelled = await ref
        .read(orderViewModelProvider.notifier)
        .cancelOrder(widget.orderId);
    if (!mounted) return;
    setState(() => _submitting = false);

    if (cancelled != null) {
      widget.onCancelled(cancelled);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('注文をキャンセルしました'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } else {
      final err = ref.read(orderViewModelProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err ?? 'キャンセルに失敗しました'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: Semantics(
        identifier: 'order_cancel_button',
        button: true,
        enabled: !_submitting,
        child: OutlinedButton.icon(
          onPressed: _submitting ? null : _confirmAndCancel,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.error,
            side: const BorderSide(color: AppColors.error),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          icon: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.cancel_outlined),
          label: const Text(
            '注文をキャンセル',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ),
    );
  }
}
