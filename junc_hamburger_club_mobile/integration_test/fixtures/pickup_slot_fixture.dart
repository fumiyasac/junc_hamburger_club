import 'package:junc_hamburger_club/data/models/pickup_slot.dart';

/// Pickup slot の固定テストデータ。
///
/// `cart_screen._SlotChip` が `DateFormat('HH:mm').format(slot.startAt.toLocal())`
/// で表示 / Semantics identifier を組み立てるため、localtime の HH:mm が
/// 決定論的である必要がある。そのため **固定日 + localtime の HH:mm を
/// 直接組み立てる** 形で生成する。
abstract final class PickupSlotFixture {
  PickupSlotFixture._();

  static const String date = '2026-01-01';

  /// localtime で HH:mm を直接組み立てた DateTime を返す。
  /// toLocal().format('HH:mm') が常に引数と一致することを保証する。
  static DateTime _at(int hour, int minute) =>
      DateTime(2026, 1, 1, hour, minute);

  /// IT-006 pickup_and_order で使う初期スロット。
  /// - 11:00 空き
  /// - 11:30 満枠 (not available)
  /// - 12:00 空き ← テストで選択する
  static final List<PickupSlot> defaultSlots = [
    PickupSlot(startAt: _at(11, 0), available: true, remaining: 10),
    PickupSlot(
      startAt: _at(11, 30),
      available: false,
      remaining: 0,
      reason: 'FULL',
    ),
    PickupSlot(startAt: _at(12, 0), available: true, remaining: 8),
    PickupSlot(startAt: _at(12, 30), available: true, remaining: 6),
  ];

  static PickupSlotDay get defaultDay => PickupSlotDay(
        date: date,
        slots: defaultSlots,
      );

  /// テスト中に "pickup_slot_12:00" を掴むのに使う期待ラベル。
  static const String selectableSlotLabel = '12:00';
}
