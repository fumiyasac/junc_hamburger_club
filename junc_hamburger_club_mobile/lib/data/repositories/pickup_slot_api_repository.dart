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
      // user-api `GET /pickup-slots` は `date=YYYY-MM-DD` クエリが必須
      // (未指定だと VALIDATION_FAILED 400 で落ちて「時刻を取得できませんでした」
      // になる)。サーバ側は JST 基準で枠を生成するため、端末 TZ に依らず
      // UTC+9 を計算して JST の「今日」を YYYY-MM-DD 化して送る。
      final jstNow = DateTime.now().toUtc().add(const Duration(hours: 9));
      final date = '${jstNow.year}-'
          '${jstNow.month.toString().padLeft(2, '0')}-'
          '${jstNow.day.toString().padLeft(2, '0')}';
      final res = await _client.get<Map<String, dynamic>>(
        ApiConstants.pickupSlots,
        queryParameters: {'date': date},
      );
      return PickupSlotDay.fromJson(res.data!['data'] as Map<String, dynamic>);
    } on DioException catch (e) {
      throw mapDioException(e);
    }
  }
}
