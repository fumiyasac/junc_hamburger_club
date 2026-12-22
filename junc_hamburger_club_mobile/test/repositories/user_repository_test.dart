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

  test('updateProfile: 200 → AppUser を返しキャッシュも更新する', () async {
    adapter.onPut(
      '/users/me',
      (server) => server.reply(200, {
        'success': true,
        'data': {
          'id': '1',
          'name': '新しい名前',
          'email': 'u@example.com',
          'profileImageUrl': null,
          'createdAt': '2026-12-01T12:00:00+09:00',
        },
      }),
      data: {'name': '新しい名前'},
    );

    final updated = await repo.updateProfile(name: '新しい名前');

    expect(updated.name, '新しい名前');
    final cached = await repo.loadStoredUser();
    expect(cached?.name, '新しい名前');
  });

  test('updateProfile: VALIDATION_FAILED → ValidationFailedException', () async {
    adapter.onPut(
      '/users/me',
      (server) =>
          server.reply(400, loadFixture('errors/validation_failed.json')),
      data: {'name': ''},
    );

    expect(
      repo.updateProfile(name: ''),
      throwsA(isA<ValidationFailedException>()),
    );
  });

  test('changePassword: 204 → 例外を投げない', () async {
    adapter.onPut(
      '/users/me/password',
      (server) => server.reply(204, null),
      data: {'currentPassword': 'oldpw1234', 'newPassword': 'newpw1234'},
    );

    await repo.changePassword(
      currentPassword: 'oldpw1234',
      newPassword: 'newpw1234',
    );
  });

  test('changePassword: 400 VALIDATION_FAILED → ValidationFailedException', () async {
    adapter.onPut(
      '/users/me/password',
      (server) =>
          server.reply(400, loadFixture('errors/validation_failed.json')),
      data: {'currentPassword': 'oldpw1234', 'newPassword': 'short'},
    );

    expect(
      repo.changePassword(
        currentPassword: 'oldpw1234',
        newPassword: 'short',
      ),
      throwsA(isA<ValidationFailedException>()),
    );
  });

  test('deleteAccount: 200 → 例外を投げない', () async {
    adapter.onDelete(
      '/users/me',
      (server) =>
          server.reply(200, {'success': true, 'message': 'Account deactivated'}),
    );

    await repo.deleteAccount();
  });

  test('deleteAccount: 401 TOKEN_INVALID → TokenInvalidException', () async {
    adapter.onDelete(
      '/users/me',
      (server) => server.reply(401, loadFixture('errors/token_invalid.json')),
    );

    expect(repo.deleteAccount(), throwsA(isA<TokenInvalidException>()));
  });
}
