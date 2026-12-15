class ApiConstants {
  static const String _host = String.fromEnvironment(
    'API_HOST',
    defaultValue: '10.0.2.2',
  );

  // user-api: /api/v1 配下。Repository は baseUrl 相対で path を書く。
  static const String baseUrl = 'http://$_host:3100/api/v1';
  static const String adminBaseUrl = 'http://$_host:8080/api/v1/admin';

  // Phase 2 で使う想定の auth エンドポイント
  static const String register = '/auth/register';
  static const String login = '/auth/login';
  static const String refresh = '/auth/refresh';
  static const String logout = '/auth/logout';
  static const String me = '/users/me';

  static const String burgers = '/burgers';
  static const String categories = '/categories';
  static const String news = '/news';
  static const String store = '/store';
  static const String appConfig = '/app-config';
  static const String pickupSlots = '/pickup-slots';

  static const String cart = '/cart';
  static const String orders = '/orders';
}
