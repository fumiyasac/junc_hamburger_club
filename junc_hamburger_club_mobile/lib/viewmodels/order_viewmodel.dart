import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/order_status_notifier.dart';
import '../data/models/cart_item.dart';
import '../data/models/order.dart';
import '../providers/providers.dart';

class OrderState {
  final Order? currentOrder;
  final List<Order> orderHistory;
  final bool isLoading;
  final String? error;

  const OrderState({
    this.currentOrder,
    this.orderHistory = const [],
    this.isLoading = false,
    this.error,
  });

  OrderState copyWith({
    Order? currentOrder,
    List<Order>? orderHistory,
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool clearCurrentOrder = false,
  }) {
    return OrderState(
      currentOrder: clearCurrentOrder ? null : (currentOrder ?? this.currentOrder),
      orderHistory: orderHistory ?? this.orderHistory,
      isLoading: isLoading ?? this.isLoading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

final orderViewModelProvider =
    NotifierProvider<OrderViewModel, OrderState>(OrderViewModel.new);

class OrderViewModel extends Notifier<OrderState> {
  @override
  OrderState build() => const OrderState();

  Future<Order?> createOrder(
    List<CartItem> items, {
    String? notes,
    String? pickupAt,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final order = await ref
          .read(orderRepositoryProvider)
          .createOrder(items, notes: notes, pickupAt: pickupAt);
      state = state.copyWith(
        currentOrder: order,
        orderHistory: [order, ...state.orderHistory],
        isLoading: false,
      );
      return order;
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
      return null;
    }
  }

  Future<Order?> refreshOrderStatus(String orderId) async {
    try {
      final order = await ref.read(orderRepositoryProvider).getOrderById(orderId);
      if (order != null) {
        state = state.copyWith(currentOrder: order);
        // ステータス変化を検知したらグローバル notifier に通知
        // (アプリ内 banner / haptic はルーター側の listener widget が描画)
        ref.read(orderStatusNotifierProvider.notifier).notify(order);
      }
      return order;
    } catch (_) {
      return null;
    }
  }

  /// 現在進行中の注文を取得する。API が 404 → null を返した場合は
  /// currentOrder を明示的にクリア (「もう進行中の注文は無い」を UI に伝える)。
  Future<void> loadCurrentOrder() async {
    try {
      final order = await ref.read(orderRepositoryProvider).getCurrentOrder();
      if (order == null) {
        state = state.copyWith(clearCurrentOrder: true);
      } else {
        state = state.copyWith(currentOrder: order);
        // ホームからの定期取得でも status 変化は通知する
        ref.read(orderStatusNotifierProvider.notifier).notify(order);
      }
    } catch (e) {
      // 認証切れ等は上位の AuthInterceptor に任せる。ここは silent fail で
      // UI が壊れないようにする (ホームバナー表示の auxiliary 取得)
    }
  }

  Future<void> loadOrderHistory() async {
    state = state.copyWith(isLoading: true);
    try {
      final orders = await ref.read(orderRepositoryProvider).getOrderHistory();
      state = state.copyWith(orderHistory: orders, isLoading: false);
    } catch (e) {
      state = state.copyWith(isLoading: false, error: e.toString());
    }
  }
}
