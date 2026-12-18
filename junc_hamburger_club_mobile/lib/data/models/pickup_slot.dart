/// `/pickup-slots` レスポンスの 1 スロットに対応するモデル。
/// user-api: #54 pickup_slot_counters が基点。
///
/// `startAt`: その日の予約開始時刻 (JST, ISO8601)
/// `available`: 予約可能か (false なら reason を表示)
/// `remaining`: 残枠数 (null なら未集計)
/// `reason`: 予約不可の理由 (`FULL` / `CLOSED` 等。UI は使い分けず文言に逃すのが安全)
class PickupSlot {
  final DateTime startAt;
  final bool available;
  final int? remaining;
  final String? reason;

  const PickupSlot({
    required this.startAt,
    required this.available,
    this.remaining,
    this.reason,
  });

  factory PickupSlot.fromJson(Map<String, dynamic> json) {
    return PickupSlot(
      startAt: DateTime.parse(json['startAt'] as String),
      available: json['available'] as bool? ?? false,
      remaining: json['remaining'] as int?,
      reason: json['reason'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'startAt': startAt.toIso8601String(),
        'available': available,
        'remaining': remaining,
        'reason': reason,
      };
}

/// `/pickup-slots` レスポンスのルート。
/// 店舗の定休 / 臨時休業の場合は `closed=true, closedReason != null` で返る。
class PickupSlotDay {
  final String date;
  final bool closed;
  final String? closedReason;
  final List<PickupSlot> slots;

  const PickupSlotDay({
    required this.date,
    this.closed = false,
    this.closedReason,
    this.slots = const [],
  });

  bool get hasAvailable => !closed && slots.any((s) => s.available);

  factory PickupSlotDay.fromJson(Map<String, dynamic> json) {
    return PickupSlotDay(
      date: json['date'] as String,
      closed: json['closed'] as bool? ?? false,
      closedReason: json['closedReason'] as String?,
      slots: (json['slots'] as List<dynamic>?)
              ?.map((e) => PickupSlot.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}
