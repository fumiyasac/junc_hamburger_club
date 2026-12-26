import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/api_client.dart';
import '../core/services/auth_store.dart';
import '../core/services/search_history_service.dart';
import '../core/services/theme_mode_service.dart';
import '../data/repositories/burger_api_repository.dart';
import '../data/repositories/burger_mock_repository.dart';
import '../data/repositories/burger_repository.dart';
import '../data/repositories/news_api_repository.dart';
import '../data/repositories/news_mock_repository.dart';
import '../data/repositories/news_repository.dart';
import '../data/repositories/cart_api_repository.dart';
import '../data/repositories/cart_mock_repository.dart';
import '../data/repositories/cart_repository.dart';
import '../data/repositories/order_api_repository.dart';
import '../data/repositories/order_mock_repository.dart';
import '../data/repositories/order_repository.dart';
import '../data/repositories/pickup_slot_api_repository.dart';
import '../data/repositories/pickup_slot_mock_repository.dart';
import '../data/repositories/pickup_slot_repository.dart';
import '../data/repositories/user_api_repository.dart';
import '../data/repositories/user_mock_repository.dart';
import '../data/repositories/user_repository.dart';

// ─── Infrastructure ────────────────────────────────────────────────────────────

/// 認証トークンの保持。accessToken はメモリ、refreshToken は secure storage。
/// UI ルーター側で `ref.read(authStoreProvider).onSignOut = () => context.go('/login');`
/// をセットしてサインアウト遷移を購読する想定 (Phase 2b で配線)。
final authStoreProvider = Provider<AuthStore>((ref) => AuthStore());

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(authStore: ref.read(authStoreProvider)),
);

/// 検索履歴ストア (SharedPreferences)。テスト時は override で差し替える。
final searchHistoryServiceProvider =
    Provider<SearchHistoryService>((ref) => SearchHistoryService());

/// ThemeMode の永続化ストア。テスト時は override で差し替える。
final themeModeServiceProvider =
    Provider<ThemeModeService>((ref) => ThemeModeService());

// ─── Repositories ──────────────────────────────────────────────────────────────

/// USE_MOCK dart-define で Api / Mock を切替。
///
/// **デフォルトは実 API** (`USE_MOCK=false`)。
/// user-api (`./scripts/dev-up.sh`) 起動済みが前提:
/// ```
/// flutter run -d "iPhone 17 Pro Max" --dart-define=API_HOST=localhost
/// flutter run -d emulator-5556         --dart-define=API_HOST=10.0.2.2
/// ```
///
/// Mock で動かしたい場合 (バックエンド不要):
/// ```
/// flutter run --dart-define=USE_MOCK=true
/// ```
/// Mock の内容は `data/sources/mock_data.dart` にあり、DB seed
/// (`init-db/02_seed_data.sql`) と 1:1 に揃えてある。
const _useMock = bool.fromEnvironment('USE_MOCK', defaultValue: false);

final burgerRepositoryProvider = Provider<BurgerRepository>((ref) {
  if (_useMock) return MockBurgerRepository();
  return ApiBurgerRepository(ref.read(apiClientProvider));
});

final newsRepositoryProvider = Provider<NewsRepository>((ref) {
  if (_useMock) return MockNewsRepository();
  return ApiNewsRepository(ref.read(apiClientProvider));
});

final cartRepositoryProvider = Provider<CartRepository>((ref) {
  if (_useMock) return MockCartRepository();
  return ApiCartRepository(ref.read(apiClientProvider));
});

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  if (_useMock) return MockOrderRepository();
  return ApiOrderRepository(ref.read(apiClientProvider));
});

final pickupSlotRepositoryProvider = Provider<PickupSlotRepository>((ref) {
  if (_useMock) return MockPickupSlotRepository();
  return ApiPickupSlotRepository(ref.read(apiClientProvider));
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  if (_useMock) return MockUserRepository();
  return ApiUserRepository(
    ref.read(apiClientProvider),
    ref.read(authStoreProvider),
  );
});
