import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:junc_hamburger_club/core/services/api_client.dart';
import 'package:junc_hamburger_club/data/repositories/pickup_slot_api_repository.dart';

import '../helpers/fixtures.dart';

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late ApiPickupSlotRepository repo;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    adapter = DioAdapter(dio: dio);
    repo = ApiPickupSlotRepository(ApiClient.forTest(dio));
  });

  test('getSlots: 200 → PickupSlotDay を返す', () async {
    adapter.onGet(
      '/pickup-slots',
      (server) => server.reply(200, loadFixture('pickup_slots.json')),
    );

    final day = await repo.getSlots();

    expect(day.date, isNotEmpty);
    expect(day.slots, isNotEmpty);
    expect(day.slots.first.available, isTrue);
  });
}
