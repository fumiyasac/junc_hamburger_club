// routerProvider が AuthStore.onSignOut をフックして、
// 強制サインアウト時に authViewModel.setLoggedOut() を呼ぶことを確認する。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/core/router/app_router.dart';
import 'package:junc_hamburger_club/data/models/user.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/auth_viewmodel.dart';

import '../helpers/fake_auth_store.dart';

void main() {
  test(
      'AuthStore.onSignOut が呼ばれたら authViewModel が isLoggedIn=false に切り替わる',
      () {
    final fakeStore = FakeAuthStore(access: 'a', refresh: 'r');
    final container = ProviderContainer(
      overrides: [
        authStoreProvider.overrideWith((_) => fakeStore),
      ],
    );
    addTearDown(container.dispose);

    // 事前: ログイン済み状態にする
    container.read(authViewModelProvider.notifier).setLoggedIn(
          AppUser(
            id: '1',
            name: 'Test',
            email: 't@example.com',
            createdAt: DateTime(2026, 12, 1),
          ),
        );
    expect(container.read(authViewModelProvider).isLoggedIn, isTrue);

    // routerProvider を読み込むと onSignOut 配線が走る
    container.read(routerProvider);
    expect(fakeStore.onSignOut, isNotNull);

    // AuthInterceptor が強制サインアウトを要求したと見立てて呼ぶ
    fakeStore.onSignOut!();

    expect(container.read(authViewModelProvider).isLoggedIn, isFalse);
  });
}
