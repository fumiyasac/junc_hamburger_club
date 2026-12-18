import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/models/pickup_slot.dart';
import '../providers/providers.dart';

/// ピックアップ時刻の選択状態と非同期取得をまとめた ViewModel。
/// AsyncNotifier の `.when()` で UI 側は状態を分岐する。
class PickupSlotState {
  final PickupSlotDay day;
  final DateTime? selectedStartAt;

  const PickupSlotState({
    required this.day,
    this.selectedStartAt,
  });

  PickupSlotState copyWith({
    PickupSlotDay? day,
    DateTime? selectedStartAt,
    bool clearSelection = false,
  }) {
    return PickupSlotState(
      day: day ?? this.day,
      selectedStartAt:
          clearSelection ? null : (selectedStartAt ?? this.selectedStartAt),
    );
  }
}

final pickupSlotViewModelProvider =
    AsyncNotifierProvider<PickupSlotViewModel, PickupSlotState>(
  PickupSlotViewModel.new,
);

class PickupSlotViewModel extends AsyncNotifier<PickupSlotState> {
  @override
  Future<PickupSlotState> build() async {
    final day = await ref.read(pickupSlotRepositoryProvider).getSlots();
    // 最初の available なスロットを選択状態にしておく (無ければ未選択)
    DateTime? initial;
    for (final s in day.slots) {
      if (s.available) {
        initial = s.startAt;
        break;
      }
    }
    return PickupSlotState(day: day, selectedStartAt: initial);
  }

  void select(DateTime startAt) {
    final s = state.value;
    if (s == null) return;
    state = AsyncValue.data(s.copyWith(selectedStartAt: startAt));
  }

  Future<void> refresh() async {
    state = const AsyncValue.loading();
    state = await AsyncValue.guard(() => build());
  }
}
