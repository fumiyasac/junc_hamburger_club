import '../models/pickup_slot.dart';

abstract class PickupSlotRepository {
  /// 今日 (または指定日) のピックアップスロットを取得する。
  /// 店舗休業時は closed=true で返る。
  Future<PickupSlotDay> getSlots();
}
