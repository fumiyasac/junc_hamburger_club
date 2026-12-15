// ApiUserRepository のテスト。
// MockUserRepository は I/O が重い (SharedPreferences) のでここでは扱わない。

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:junc_hamburger_club/core/services/api_client.dart';
import 'package:junc_hamburger_club/core/services/api_exception.dart';
import 'package:junc_hamburger_club/data/repositories/user_api_repository.dart';

import '../helpers/fake_auth_store.dart';
import '../helpers/fixtures.dart';

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late FakeAuthStore store;
  late ApiUserRepository repo;

  setUp(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    adapter = DioAdapter(dio: dio);
    store = FakeAuthStore();
    repo = ApiUserRepository(ApiClient.forTest(dio), store);
  });

  test('login: 200 → user を返し、access/refresh を AuthStore に保存する', () async {
    adapter.onPost(
      '/auth/login',
      (server) => server.reply(200, loadFixture('auth_login.json')),
      data: {'email': 'u@example.com', 'password': 'pw'},
    );

    final result = await repo.login('u@example.com', 'pw');

    expect(result.user.email, contains('@'));
    expect(result.token, '<access_token>');
    expect(store.readAccessToken(), '<access_token>');
    expect(await store.readRefreshToken(), '<refresh_token>');
  });

  test('register: 200 → user を返し、access/refresh を AuthStore に保存する',
      () async {
    // register 用 fixture は未配置なので auth_login で代用 (shape は同一)。
    adapter.onPost(
      '/auth/register',
      (server) => server.reply(201, loadFixture('auth_login.json')),
      data: {'name': 'New', 'email': 'new@example.com', 'password': 'pw'},
    );

    final result = await repo.register('New', 'new@example.com', 'pw');

    expect(result.user, isNotNull);
    expect(store.readAccessToken(), '<access_token>');
  });

  test('login: USER_LOGIN_FAILED → UserLoginFailedException を投げる', () async {
    adapter.onPost(
      '/auth/login',
      (server) =>
          server.reply(401, loadFixture('errors/user_login_failed.json')),
      data: {'email': 'u@example.com', 'password': 'wrong'},
    );

    expect(
      repo.login('u@example.com', 'wrong'),
      throwsA(isA<UserLoginFailedException>()),
    );
  });

  test('login: VALIDATION_FAILED 422 → ValidationFailedException を投げる',
      () async {
    adapter.onPost(
      '/auth/login',
      (server) =>
          server.reply(422, loadFixture('errors/validation_failed.json')),
      data: {'email': 'bad', 'password': 'pw'},
    );

    expect(
      repo.login('bad', 'pw'),
      throwsA(isA<ValidationFailedException>()),
    );
  });

  test('clearUser: AuthStore もクリアする', () async {
    store.writeAccessToken('a');
    await store.writeRefreshToken('r');

    await repo.clearUser();

    expect(store.readAccessToken(), isNull);
    expect(await store.readRefreshToken(), isNull);
  });
}
