// AuthInterceptor のテスト。
//
// docs/flutter_auth_guide.md の挙動を網羅:
// - onRequest: accessToken を Bearer 付与、/auth/refresh には付与しない
// - 401 TOKEN_EXPIRED → /auth/refresh 呼び出し → 元リクエスト再送
// - 並列 401 → refresh は 1 回だけ (mutex)
// - 401 TOKEN_INVALID / TOKEN_REUSE_DETECTED / USER_DEACTIVATED → サインアウト
//
// マッチ戦略: http_mock_adapter の matcher `headers` で期待 Authorization を
// 指定することで、「期待通りのヘッダが送られたか」をマッチ成否として検証する。

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http_mock_adapter/http_mock_adapter.dart';
import 'package:junc_hamburger_club/core/services/auth_interceptor.dart';

import '../helpers/fake_auth_store.dart';

void main() {
  late Dio dio;
  late DioAdapter adapter;
  late FakeAuthStore store;

  setUp(() {
    dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    adapter = DioAdapter(dio: dio);
    store = FakeAuthStore(access: 'old-access', refresh: 'old-refresh');
    dio.interceptors.add(AuthInterceptor(dio, store));
  });

  test('onRequest: accessToken を Bearer として付与する', () async {
    // matcher の headers に期待値を書く。ヘッダが一致しないとマッチせず
    // AssertionError がスローされる。
    adapter.onGet(
      '/users/me',
      (server) => server.reply(200, {'success': true, 'data': {}}),
      headers: {'Authorization': 'Bearer old-access'},
    );

    final res = await dio.get('/users/me');
    expect(res.statusCode, 200);
  });

  test('TOKEN_MISSING 401 → /auth/refresh → 元リクエスト再送 200', () async {
    // アプリ再起動直後の挙動を再現: accessToken がメモリに無く、
    // Authorization ヘッダが付かずに server が TOKEN_MISSING を返す。
    // refreshToken が残っていれば自動復元できる (TOKEN_EXPIRED と同等の扱い)。
    store = FakeAuthStore(access: null, refresh: 'persisted-refresh');
    dio = Dio(BaseOptions(baseUrl: 'http://localhost'));
    adapter = DioAdapter(dio: dio);
    dio.interceptors.add(AuthInterceptor(dio, store));

    adapter
      ..onGet(
        '/users/me',
        (server) => server.reply(401, {
          'success': false,
          'error': {'code': 'TOKEN_MISSING', 'message': 'no auth header'},
        }),
      )
      ..onPost(
        '/auth/refresh',
        (server) => server.reply(200, {
          'success': true,
          'data': {
            'accessToken': 'new-access',
            'refreshToken': 'new-refresh',
          },
        }),
        data: {'refreshToken': 'persisted-refresh'},
      )
      ..onGet(
        '/users/me',
        (server) => server.reply(200, {'success': true, 'data': {'id': '1'}}),
        headers: {'Authorization': 'Bearer new-access'},
      );

    final res = await dio.get<Map<String, dynamic>>('/users/me');
    expect(res.statusCode, 200);
    expect(store.readAccessToken(), 'new-access');
  });

  test('TOKEN_EXPIRED 401 → /auth/refresh → 元リクエスト再送 200', () async {
    adapter
      ..onGet(
        '/users/me',
        (server) => server.reply(401, {
          'success': false,
          'error': {'code': 'TOKEN_EXPIRED', 'message': 'expired'},
        }),
        headers: {'Authorization': 'Bearer old-access'},
      )
      ..onPost(
        '/auth/refresh',
        (server) => server.reply(200, {
          'success': true,
          'data': {
            'accessToken': 'new-access',
            'refreshToken': 'new-refresh',
          },
        }),
        data: {'refreshToken': 'old-refresh'},
      )
      ..onGet(
        '/users/me',
        (server) => server.reply(200, {'success': true, 'data': {'id': '1'}}),
        headers: {'Authorization': 'Bearer new-access'},
      );

    final res = await dio.get<Map<String, dynamic>>('/users/me');

    expect(res.statusCode, 200);
    expect(store.readAccessToken(), 'new-access');
    expect(await store.readRefreshToken(), 'new-refresh');
  });

  test('並列 401 TOKEN_EXPIRED → refresh は 1 回だけ発火する (mutex)', () async {
    int refreshCalled = 0;

    adapter
      ..onGet(
        '/users/me',
        (server) => server.reply(401, {
          'success': false,
          'error': {'code': 'TOKEN_EXPIRED', 'message': 'expired'},
        }),
        headers: {'Authorization': 'Bearer old-access'},
      )
      ..onGet(
        '/burgers',
        (server) => server.reply(401, {
          'success': false,
          'error': {'code': 'TOKEN_EXPIRED', 'message': 'expired'},
        }),
        headers: {'Authorization': 'Bearer old-access'},
      )
      ..onPost(
        '/auth/refresh',
        (server) {
          refreshCalled++;
          return server.reply(200, {
            'success': true,
            'data': {
              'accessToken': 'new-access',
              'refreshToken': 'new-refresh',
            },
          });
        },
        data: {'refreshToken': 'old-refresh'},
      )
      ..onGet(
        '/users/me',
        (server) => server.reply(200, {'success': true, 'data': {'id': '1'}}),
        headers: {'Authorization': 'Bearer new-access'},
      )
      ..onGet(
        '/burgers',
        (server) => server.reply(
          200,
          {'success': true, 'data': {'burgers': []}},
        ),
        headers: {'Authorization': 'Bearer new-access'},
      );

    final results = await Future.wait([
      dio.get<Map<String, dynamic>>('/users/me'),
      dio.get<Map<String, dynamic>>('/burgers'),
    ]);

    expect(results.map((r) => r.statusCode), [200, 200]);
    expect(refreshCalled, 1, reason: 'mutex により refresh は 1 回だけ発火するはず');
  });

  test('401 TOKEN_INVALID → サインアウトコールバック + ストアクリア', () async {
    adapter.onGet(
      '/users/me',
      (server) => server.reply(401, {
        'success': false,
        'error': {'code': 'TOKEN_INVALID', 'message': 'invalid'},
      }),
      headers: {'Authorization': 'Bearer old-access'},
    );

    try {
      await dio.get('/users/me');
      fail('should have thrown');
    } on DioException {
      // expected
    }

    expect(store.signOutCalled, 1);
    expect(store.readAccessToken(), isNull);
    expect(await store.readRefreshToken(), isNull);
  });

  test('401 USER_DEACTIVATED → サインアウト', () async {
    adapter.onGet(
      '/users/me',
      (server) => server.reply(401, {
        'success': false,
        'error': {'code': 'USER_DEACTIVATED', 'message': 'deactivated'},
      }),
      headers: {'Authorization': 'Bearer old-access'},
    );

    try {
      await dio.get('/users/me');
      fail('should have thrown');
    } on DioException {
      // expected
    }

    expect(store.signOutCalled, 1);
  });
}
