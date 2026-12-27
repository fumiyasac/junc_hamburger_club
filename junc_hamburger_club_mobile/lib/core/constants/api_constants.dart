class ApiConstants {
  static const String _host = String.fromEnvironment(
    'API_HOST',
    defaultValue: '10.0.2.2',
  );

  // user-api: /api/v1 配下。Repository は baseUrl 相対で path を書く。
  static const String baseUrl = 'http://$_host:3100/api/v1';
  static const String adminBaseUrl = 'http://$_host:8080/api/v1/admin';

  /// バーガー画像の配信元。user-api は画像を持たないため、webfront
  /// (`junc_hamburger_club_webfront/public/burgers/N.jpg`) を静的配信元として使う。
  /// API レスポンスの `imageUrl` が `/burgers/*` のような相対パスのとき、
  /// この prefix を付けて `http://host:3002/burgers/N.jpg` に解決する。
  static const String imageBaseUrl = 'http://$_host:3002';

  // Phase 2 で使う想定の auth エンドポイント
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String me = '/users/me';

  static const String burgers = '/burgers';
  // user-api 側は burger.routes.ts 配下 (`/burgers/categories`) に実装されている。
  // `/api/v1/categories` ではないので注意。
  static const String categories = '/burgers/categories';
  static const String news = '/news';
  static const String store = '/store';
  static const String appConfig = '/app-config';
  static const String pickupSlots = '/pickup-slots';

  static const String cart = '/cart';
  static const String orders = '/orders';
}
