import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/pickup_slot.dart';

import '../helpers/fixtures.dart';

void main() {
  test('PickupSlotDay.fromJson: /pickup-slots fixture を解析できる', () {
    final data = loadFixtureData('pickup_slots.json');
    final day = PickupSlotDay.fromJson(data);

    expect(day.date, isNotEmpty);
    expect(day.closed, isFalse);
    expect(day.slots, isNotEmpty);
    final first = day.slots.first;
    expect(first.startAt, isA<DateTime>());
    expect(first.available, isTrue);
    expect(first.remaining, 4);
  });

  test('hasAvailable: closed=true → false、空枠無し → false、1 件でも available → true',
      () {
    const closed =
        PickupSlotDay(date: '2026-12-18', closed: true, closedReason: '定休日');
    expect(closed.hasAvailable, isFalse);

    final allFull = PickupSlotDay(
      date: '2026-12-18',
      slots: [
        PickupSlot(startAt: DateTime(2026, 12, 18, 12), available: false),
      ],
    );
    expect(allFull.hasAvailable, isFalse);

    final hasOne = PickupSlotDay(
      date: '2026-12-18',
      slots: [
        PickupSlot(startAt: DateTime(2026, 12, 18, 12), available: false),
        PickupSlot(startAt: DateTime(2026, 12, 18, 13), available: true),
      ],
    );
    expect(hasOne.hasAvailable, isTrue);
  });
}
