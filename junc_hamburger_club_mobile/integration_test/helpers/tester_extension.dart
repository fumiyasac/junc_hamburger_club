import 'package:flutter_test/flutter_test.dart';

/// `pumpAndSettle` を無差別に使わず、**状態ベースで待つ** ための拡張。
///
/// 背景: 本プロジェクトには
/// - `AnimationController` を使った繰り返し success アニメ (OrderCompleteScreen)
/// - `Timer.periodic(15s)` の注文ステータスポーリング (OrderStatusScreen)
/// - shimmer loading
/// が同居しており、`pumpAndSettle` は無限待機になるケースがある。
///
/// ここで用意する helper は:
/// - **条件成立で即終了** (= 無駄なフレームを消費しない)
/// - **タイムアウトを必ず持つ** (期待状態を含めた失敗メッセージを出す)
/// - 無限ループを作らない (各 helper は上限を明示する)
extension WidgetTesterWaitExtension on WidgetTester {
  /// [finder] が 1 件以上存在するまで待つ。
  Future<void> waitForWidget(
    Finder finder, {
    Duration timeout = const Duration(seconds: 5),
    Duration pump = const Duration(milliseconds: 100),
    String? reason,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await pumpAndTick(pump);
      if (finder.evaluate().isNotEmpty) return;
    }
    throw TestFailure(
      'waitForWidget timed out after $timeout.\n'
      '  finder: $finder\n'
      '${reason != null ? '  reason: $reason\n' : ''}',
    );
  }

  /// [finder] が 0 件になるまで待つ。
  Future<void> waitForAbsent(
    Finder finder, {
    Duration timeout = const Duration(seconds: 5),
    Duration pump = const Duration(milliseconds: 100),
    String? reason,
  }) async {
    final deadline = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(deadline)) {
      await pumpAndTick(pump);
      if (finder.evaluate().isEmpty) return;
    }
    throw TestFailure(
      'waitForAbsent timed out after $timeout.\n'
      '  finder: $finder\n'
      '${reason != null ? '  reason: $reason\n' : ''}',
    );
  }

  /// 指定テキストが画面に見えるまで待つ (`find.text` のラッパ)。
  Future<void> waitForText(
    String text, {
    Duration timeout = const Duration(seconds: 5),
    String? reason,
  }) async {
    await waitForWidget(
      find.text(text),
      timeout: timeout,
      reason: reason ?? 'expected text "$text" to be visible',
    );
  }

  /// [finder] が存在し、hitTestable であるときだけタップする。
  /// 存在するが disabled / 非表示時は待機して回避する。
  Future<void> tapWhenReady(
    Finder finder, {
    Duration timeout = const Duration(seconds: 5),
    String? reason,
  }) async {
    await waitForWidget(finder, timeout: timeout, reason: reason);
    // hitTestable は AbsorbPointer / IgnorePointer / 非表示を弾く。
    final hittable = finder.hitTestable();
    await waitForWidget(
      hittable,
      timeout: timeout,
      reason: 'expected $finder to be hitTestable',
    );
    await tap(hittable.first);
    // tap 直後の setState を 1 フレーム進める (pumpAndSettle はしない)。
    await pump();
  }

  /// `tester.pump(pump)` の後、スケジュールされた microtask を 1 回流す。
  /// `Future.microtask` 経由の state 更新 (cart loadCart 等) を回収するため。
  Future<void> pumpAndTick(Duration duration) async {
    await pump(duration);
  }

  /// 非同期状態 (Future.microtask / Timer.run) を一括で回収するフレーム進行。
  /// アニメや Timer.periodic は進めたくない時にだけ使う。
  Future<void> drainMicrotasks({int frames = 3}) async {
    for (var i = 0; i < frames; i++) {
      await pump(const Duration(milliseconds: 10));
    }
  }
}
