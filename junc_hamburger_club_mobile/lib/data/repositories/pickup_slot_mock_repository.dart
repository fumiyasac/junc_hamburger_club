import '../models/pickup_slot.dart';
import 'pickup_slot_repository.dart';

/// 開発用の Mock。
/// 11:00〜20:30 を 15 分刻みで並べ、ランダム要素なしで 3 番目を売切に、
/// 終盤を残り少なめに設定する。日付は呼び出し時刻のローカル「今日」。
class MockPickupSlotRepository implements PickupSlotRepository {
  @override
  Future<PickupSlotDay> getSlots() async {
    await Future.delayed(const Duration(milliseconds: 300));
    final now = DateTime.now();
    final date =
        '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

    final slots = <PickupSlot>[];
    // 11:00 開始 → 20:30 まで 15 分刻み (計 39 枠)
    DateTime t = DateTime(now.year, now.month, now.day, 11);
    const end = Duration(hours: 9, minutes: 30);
    final limit = t.add(end);
    var index = 0;
    while (t.isBefore(limit)) {
      final isFull = index == 2;
      final isLow = index > 30;
      slots.add(
        PickupSlot(
          startAt: t,
          available: !isFull,
          remaining: isFull ? 0 : (isLow ? 1 : 4),
          reason: isFull ? 'FULL' : null,
        ),
      );
      t = t.add(const Duration(minutes: 15));
      index++;
    }

    return PickupSlotDay(date: date, closed: false, slots: slots);
  }
}
