import 'package:dio/dio.dart';

import '../../core/constants/api_constants.dart';
import '../../core/services/api_client.dart';
import '../../core/services/error_mapping.dart';
import '../models/pickup_slot.dart';
import 'pickup_slot_repository.dart';

class ApiPickupSlotRepository implements PickupSlotRepository {
  final ApiClient _client;

  ApiPickupSlotRepository(this._client);

  @override
  Future<PickupSlotDay> getSlots() async {
    try {
      final res =
          await _client.get<Map<String, dynamic>>(ApiConstants.pickupSlots);
      return PickupSlotDay.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
