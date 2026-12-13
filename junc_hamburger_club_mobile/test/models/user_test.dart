import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/user.dart';

import '../helpers/fixtures.dart';

void main() {
  test('AppUser.fromJson: /users/me が解析できる', () {
    final data = loadFixtureData('user_me.json');

    final user = AppUser.fromJson(data);

    expect(user.id, isNotEmpty);
    expect(user.name, isNotEmpty);
    expect(user.email, contains('@'));
    expect(user.createdAt, isA<DateTime>());
  });

  test('AppUser.fromJson: auth_login レスポンスの data.user も同じ shape', () {
    final loginData = loadFixtureData('auth_login.json');
    final userJson = loginData['user'] as Map<String, dynamic>;

    final user = AppUser.fromJson(userJson);

    expect(user.id, isNotEmpty);
    expect(user.email, contains('@'));
  });
}
