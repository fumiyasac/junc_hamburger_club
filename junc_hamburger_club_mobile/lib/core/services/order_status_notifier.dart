import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/order.dart';

/// 注文ステータスが変化したときに発火するイベント。
class OrderStatusChangeEvent {
  final Order order;
  final OrderStatus? previous;
  final OrderStatus current;

  const OrderStatusChangeEvent({
    required this.order,
    required this.previous,
    required this.current,
  });

  /// 新規注文 (previous なし) ではなく **変化** したイベントかどうか。
  bool get isRealTransition => previous != null && previous != current;
}

/// 最新の status 変化イベントを保持する軽量 Notifier。
///
/// OrderViewModel が refreshOrderStatus / createOrder で status を観測した
/// タイミングで `notify()` を呼ぶ。UI 層 (ルーター配下の listener widget)
/// は `select((e) => e)` で監視して MaterialBanner を出す。
class OrderStatusNotifier extends Notifier<OrderStatusChangeEvent?> {
  final Map<String, OrderStatus> _last = {};

  @override
  OrderStatusChangeEvent? build() => null;

  /// `order.status` が前回観測値と異なるときのみイベントを発火する。
  /// 初回観測 (previous なし) はイベントを発火しない (アプリ起動直後の
  /// ノイズを避ける)。
  void notify(Order order) {
    final prev = _last[order.id];
    _last[order.id] = order.status;
    if (prev == null || prev == order.status) {
      return;
    }
    state = OrderStatusChangeEvent(
      order: order,
      previous: prev,
      current: order.status,
    );
  }

  /// UI 側がイベントを処理した後に呼び出し、同一イベントの再表示を防ぐ。
  void consume() {
    state = null;
  }

  /// テスト / サインアウト時にリセット。
  void reset() {
    _last.clear();
    state = null;
  }
}

final orderStatusNotifierProvider =
    NotifierProvider<OrderStatusNotifier, OrderStatusChangeEvent?>(
  OrderStatusNotifier.new,
);
