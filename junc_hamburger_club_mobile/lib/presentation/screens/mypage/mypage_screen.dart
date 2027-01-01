import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_keys.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/models/order.dart';
import '../../../providers/providers.dart';
import '../../../viewmodels/auth_viewmodel.dart';
import '../../../viewmodels/order_viewmodel.dart';
import '../../../viewmodels/theme_mode_viewmodel.dart';

/// マイページタブ:
///   - プロフィール (ユーザー名・メール・アイコン)
///   - 注文履歴 (loadOrderHistory を初回取得、pull-to-refresh)
///   - ログアウト (userRepo.clearUser → authViewModel.setLoggedOut)
///
/// 注文詳細遷移は既存の /order-status/:orderId を再利用する。
class MypageScreen extends ConsumerStatefulWidget {
  const MypageScreen({super.key});

  @override
  ConsumerState<MypageScreen> createState() => _MypageScreenState();
}

class _MypageScreenState extends ConsumerState<MypageScreen> {
  @override
  void initState() {
    super.initState();
    // AsyncNotifier でないので初回 build 後に手動で呼ぶ
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(orderViewModelProvider.notifier).loadOrderHistory();
    });
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authViewModelProvider.select((s) => s.user));
    final orderState = ref.watch(orderViewModelProvider);

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: () =>
              ref.read(orderViewModelProvider.notifier).loadOrderHistory(),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            children: [
              Text(
                '👤 マイページ',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              _ProfileCard(userName: user?.name, userEmail: user?.email),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => context.push('/profile/edit'),
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: const Text('プロフィール編集'),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '📋 注文履歴',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              if (orderState.isLoading && orderState.orderHistory.isEmpty)
                const _LoadingState()
              else if (orderState.orderHistory.isEmpty)
                const _EmptyOrdersState()
              else
                ...orderState.orderHistory.map(
                  (o) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _OrderHistoryCard(order: o),
                  ),
                ),
              if (orderState.error != null) ...[
                const SizedBox(height: 12),
                Text(
                  '履歴の取得に失敗しました',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.error,
                      ),
                ),
              ],
              const SizedBox(height: 24),
              const _ThemeModeSection(),
              const SizedBox(height: 12),
              _LinkRow(
                icon: Icons.help_outline_rounded,
                label: 'ヘルプ・お問い合わせ',
                onTap: () => context.push('/support'),
              ),
              const SizedBox(height: 12),
              _SignOutButton(
                onPressed: () => _confirmSignOut(context, ref),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('ログアウト'),
        content: const Text('ログアウトしますか?保存された注文情報はサーバー側に残ります。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('キャンセル'),
          ),
          ElevatedButton(
            key: AppKeys.mypageSignOutConfirmButton,
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ログアウト'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;

    // UserRepository.clearUser → SharedPreferences + AuthStore 両方をクリア
    // (ApiUserRepository の実装、Mock 側は SharedPreferences のみ)
    await ref.read(userRepositoryProvider).clearUser();
    ref.read(authViewModelProvider.notifier).setLoggedOut();
    // 以降は routerProvider の redirect が /onboarding に戻す
  }
}

class _ProfileCard extends StatelessWidget {
  final String? userName;
  final String? userEmail;

  const _ProfileCard({this.userName, this.userEmail});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.primary, AppColors.primaryDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: Colors.white,
            child: Text(
              (userName?.isNotEmpty == true)
                  ? userName![0].toUpperCase()
                  : '?',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w800,
                  ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userName ?? 'ゲスト',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (userEmail != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    userEmail!,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.85),
                      fontSize: 13,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderHistoryCard extends StatelessWidget {
  final Order order;

  const _OrderHistoryCard({required this.order});

  @override
  Widget build(BuildContext context) {
    final itemSummary = order.items.isEmpty
        ? '—'
        : order.items
            .map((i) => '${i.burgerName} × ${i.quantity}')
            .join(' / ');
    return Semantics(
      identifier: 'order_history_card_${order.id}',
      button: true,
      label: '注文 ${order.orderNumber}',
      child: GestureDetector(
        onTap: () => context.push('/order-status/${order.id}'),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                color: AppColors.cardShadow,
                blurRadius: 8,
                offset: Offset(0, 2),
              ),
            ],
          ),
          // 旧実装は orderNumber と status badge を同じ Row に並べ、しかも
          // 右側に 価格 + chevron を直接置いていたため、注文番号が
          // 「JUNC-20261227-7915」のように長いと右方向に 35〜47px オーバー
          // フローして badge / 価格が画面外に出ていた。
          // 対策: 1 行目 = Expanded(orderNumber ellipsis) + badge、
          //       2 行目 = itemSummary + 価格 (Spacer 区切り)、
          //       3 行目 = 日時 + chevron にして横幅を安定させる。
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(order.status.emoji, style: const TextStyle(fontSize: 28)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            order.orderNumber,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        _StatusBadge(status: order.status),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            itemSummary,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '¥${order.totalAmount.toInt()}',
                          style: Theme.of(context)
                              .textTheme
                              .titleSmall
                              ?.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      DateFormat('MM/dd HH:mm').format(order.createdAt.toLocal()),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onSurface
                                .withValues(alpha: 0.45),
                          ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: Theme.of(context)
                    .colorScheme
                    .onSurface
                    .withValues(alpha: 0.45),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final OrderStatus status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg;
    switch (status) {
      case OrderStatus.completed:
        bg = AppColors.success;
      case OrderStatus.cancelled:
        bg = Theme.of(context).colorScheme.onSurfaceVariant;
      case OrderStatus.ready:
        bg = AppColors.warning;
      case OrderStatus.preparing:
      case OrderStatus.received:
        bg = AppColors.primary;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: bg.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.label,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: bg,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _LoadingState extends StatelessWidget {
  const _LoadingState();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 32),
      child: Center(
        child: SizedBox(
          width: 24,
          height: 24,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );
  }
}

class _EmptyOrdersState extends StatelessWidget {
  const _EmptyOrdersState();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Text('🧾', style: TextStyle(fontSize: 40)),
          const SizedBox(height: 8),
          Text(
            'まだ注文履歴がありません',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
          ),
        ],
      ),
    );
  }
}

/// テーマモード切替セクション。system / light / dark の 3 択を SegmentedButton
/// 風の chip 列で選ばせ、SharedPreferences に永続化する (ThemeModeService 経由)。
class _ThemeModeSection extends ConsumerWidget {
  const _ThemeModeSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themeModeProvider);
    final cs = Theme.of(context).colorScheme;

    Future<void> onSelect(ThemeMode mode) =>
        ref.read(themeModeProvider.notifier).set(mode);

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
          Text(
            '🎨 テーマ',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'システムに合わせる / 常にライト / 常にダークから選べます',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _ThemeChoice(
                  label: 'システム',
                  icon: Icons.phone_iphone_rounded,
                  selected: current == ThemeMode.system,
                  onTap: () => onSelect(ThemeMode.system),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ThemeChoice(
                  label: 'ライト',
                  icon: Icons.light_mode_rounded,
                  selected: current == ThemeMode.light,
                  onTap: () => onSelect(ThemeMode.light),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ThemeChoice(
                  label: 'ダーク',
                  icon: Icons.dark_mode_rounded,
                  selected: current == ThemeMode.dark,
                  onTap: () => onSelect(ThemeMode.dark),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ThemeChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Semantics(
      identifier: 'theme_mode_$label',
      button: true,
      selected: selected,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.primary.withValues(alpha: 0.12)
                : cs.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? AppColors.primary : Colors.transparent,
              width: 1.5,
            ),
          ),
          child: Column(
            children: [
              Icon(
                icon,
                size: 20,
                color: selected ? AppColors.primary : cs.onSurfaceVariant,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: selected ? AppColors.primary : cs.onSurface,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LinkRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _LinkRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    // `Container(decoration: BoxDecoration(color: ...)) > ListTile` 配置は
    // Flutter の debug 検査で "ListTile background color or ink splashes may
    // be invisible" assertion を発火させる。これは integration_test IT-007 で
    // benign 警告として `FlutterError.onError` で回避していたが、本 PR で根本
    // 対策: `Material` 祖先を明示して ink splash を正しいレイヤーに描画させる。
    //
    // `Material(color: Colors.transparent)` で包むことで:
    //   - 背景色は外側 Container が維持 (視覚上の変化なし)
    //   - ink splash は Material 上で描画され、assertion が解消
    //   - ClipRRect で角丸内に ink splash を収める
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: cs.onSurfaceVariant),
          title: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
          ),
          trailing: Icon(
            Icons.chevron_right_rounded,
            color: cs.onSurface.withValues(alpha: 0.45),
          ),
          onTap: onTap,
        ),
      ),
    );
  }
}

class _SignOutButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _SignOutButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: 48,
      child: OutlinedButton.icon(
        key: AppKeys.mypageSignOutButton,
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.error,
          side: const BorderSide(color: AppColors.error),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
        icon: const Icon(Icons.logout_rounded),
        label: const Text('ログアウト', style: TextStyle(fontWeight: FontWeight.w700)),
      ),
    );
  }
}
