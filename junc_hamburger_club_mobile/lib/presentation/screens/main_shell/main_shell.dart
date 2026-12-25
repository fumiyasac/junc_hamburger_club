import 'package:badges/badges.dart' as badges;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/order_status_notifier.dart';
import '../../../core/theme/app_theme.dart';
import '../../../viewmodels/cart_viewmodel.dart';

class MainShell extends ConsumerStatefulWidget {
  final Widget child;

  const MainShell({super.key, required this.child});

  @override
  ConsumerState<MainShell> createState() => _MainShellState();
}

class _MainShellState extends ConsumerState<MainShell> {
  int _locationToIndex(BuildContext context) {
    final location = GoRouterState.of(context).matchedLocation;
    if (location.startsWith('/search')) return 1;
    if (location.startsWith('/cart')) return 2;
    if (location.startsWith('/mypage')) return 3;
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    // ステータス変化イベントを購読してアプリ内通知を表示する
    // (ホーム / 検索 / カート / マイページのいずれにいても発火する)
    ref.listen<OrderStatusChangeEvent?>(
      orderStatusNotifierProvider,
      (previous, next) {
        if (next == null || !next.isRealTransition) return;
        _showStatusBanner(context, next);
      },
    );

    final cartItemCount = ref.watch(
      cartViewModelProvider.select((s) => s.itemCount),
    );
    final selectedIndex = _locationToIndex(context);

    return Scaffold(
      body: widget.child,
      bottomNavigationBar: _BottomNav(
        selectedIndex: selectedIndex,
        cartItemCount: cartItemCount,
        onTap: (index) {
          switch (index) {
            case 0:
              context.go('/home');
            case 1:
              context.go('/search');
            case 2:
              context.go('/cart');
            case 3:
              context.go('/mypage');
          }
        },
      ),
    );
  }

  /// MaterialBanner でトップから通知を出し、tap で注文状況画面に飛ばす。
  /// HapticFeedback で軽い触覚フィードバックも添える。
  /// 自動 dismiss はせず、ユーザー操作で閉じる (重要情報なので誤タップ流れを防ぐ)。
  void _showStatusBanner(
    BuildContext context,
    OrderStatusChangeEvent event,
  ) {
    HapticFeedback.mediumImpact();
    final messenger = ScaffoldMessenger.of(context);
    messenger.clearMaterialBanners();
    messenger.showMaterialBanner(
      MaterialBanner(
        backgroundColor: AppColors.primary.withValues(alpha: 0.12),
        leading: Text(event.current.emoji, style: const TextStyle(fontSize: 28)),
        content: Text(
          '注文 ${event.order.orderNumber} が「${event.current.label}」に更新されました',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              ref.read(orderStatusNotifierProvider.notifier).consume();
              context.push('/order-status/${event.order.id}');
            },
            child: const Text('確認する'),
          ),
          TextButton(
            onPressed: () {
              messenger.hideCurrentMaterialBanner();
              ref.read(orderStatusNotifierProvider.notifier).consume();
            },
            child: const Text('閉じる'),
          ),
        ],
      ),
    );
  }
}

class _BottomNav extends StatelessWidget {
  final int selectedIndex;
  final int cartItemCount;
  final ValueChanged<int> onTap;

  const _BottomNav({
    required this.selectedIndex,
    required this.cartItemCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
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
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _NavItem(
                icon: Icons.home_rounded,
                label: 'ホーム',
                isSelected: selectedIndex == 0,
                onTap: () => onTap(0),
              ),
              _NavItem(
                icon: Icons.search_rounded,
                label: '検索',
                isSelected: selectedIndex == 1,
                onTap: () => onTap(1),
              ),
              _CartNavItem(
                isSelected: selectedIndex == 2,
                itemCount: cartItemCount,
                onTap: () => onTap(2),
              ),
              _NavItem(
                icon: Icons.person_rounded,
                label: 'マイページ',
                isSelected: selectedIndex == 3,
                onTap: () => onTap(3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: 'bottom_nav_$label',
      label: label,
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Icon(
                icon,
                color: isSelected
                    ? AppColors.primary
                    : Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.45),
                size: 26,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isSelected
                    ? AppColors.primary
                    : Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.45),
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CartNavItem extends StatelessWidget {
  final bool isSelected;
  final int itemCount;
  final VoidCallback onTap;

  const _CartNavItem({
    required this.isSelected,
    required this.itemCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      identifier: 'bottom_nav_カート',
      label: 'カート',
      button: true,
      selected: isSelected,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.12)
                    : Colors.transparent,
                borderRadius: BorderRadius.circular(20),
              ),
              child: badges.Badge(
                showBadge: itemCount > 0,
                badgeContent: Text(
                  itemCount > 9 ? '9+' : '$itemCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 9,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                badgeStyle: const badges.BadgeStyle(
                  badgeColor: AppColors.primary,
                  padding: EdgeInsets.all(4),
                ),
                child: Icon(
                  Icons.shopping_cart_rounded,
                  color: isSelected
                      ? AppColors.primary
                      : Theme.of(context)
                          .colorScheme
                          .onSurface
                          .withValues(alpha: 0.45),
                  size: 26,
                ),
              ),
            ),
            const SizedBox(height: 2),
            Text(
              'カート',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: isSelected
                    ? AppColors.primary
                    : Theme.of(context)
                        .colorScheme
                        .onSurface
                        .withValues(alpha: 0.45),
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
