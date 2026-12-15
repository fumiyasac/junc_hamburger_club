import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/api_client.dart';
import '../data/repositories/burger_api_repository.dart';
import '../data/repositories/burger_mock_repository.dart';
import '../data/repositories/burger_repository.dart';
import '../data/repositories/cart_repository.dart';
import '../data/repositories/order_repository.dart';
import '../data/repositories/user_repository.dart';

// ─── Infrastructure ────────────────────────────────────────────────────────────

final apiClientProvider = Provider<ApiClient>((ref) => ApiClient());

// ─── Repositories ──────────────────────────────────────────────────────────────

/// USE_MOCK dart-define で Api / Mock を切替。デフォルトは実 API。
/// - 実 API: `flutter run --dart-define=API_HOST=localhost` (iOS) /
///   `--dart-define=API_HOST=10.0.2.2` (Android)
/// - Mock: `--dart-define=USE_MOCK=true` (バックエンド不要、CI / Maestro 想定)
const _useMock = bool.fromEnvironment('USE_MOCK', defaultValue: false);

final burgerRepositoryProvider = Provider<BurgerRepository>((ref) {
  if (_useMock) return MockBurgerRepository();
  return ApiBurgerRepository(ref.read(apiClientProvider));
});

// Phase 2 で Api 実装に差し替え予定
final cartRepositoryProvider = Provider<CartRepository>(
  (ref) => CartRepositoryImpl(),
);

final orderRepositoryProvider = Provider<OrderRepository>(
  (ref) => OrderRepositoryImpl(),
);

final userRepositoryProvider = Provider<UserRepository>(
  (ref) => UserRepositoryImpl(),
);
