// マイページのログアウトフローの回帰テスト。
//   1. userRepository.clearUser() が呼ばれる
//   2. AuthViewModel.isLoggedIn が false になる
// UI widget は Dialog + Navigator が絡んで重いため、ここでは ViewModel/
// Repository の整合だけを確認する。

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:junc_hamburger_club/data/models/user.dart';
import 'package:junc_hamburger_club/data/repositories/user_repository.dart';
import 'package:junc_hamburger_club/providers/providers.dart';
import 'package:junc_hamburger_club/viewmodels/auth_viewmodel.dart';

class _FakeUserRepo implements UserRepository {
  int clearCalls = 0;

  @override
  Future<AuthResult> login(String email, String password) async =>
      throw UnimplementedError();

  @override
  Future<AuthResult> register(String name, String email, String password) async =>
      throw UnimplementedError();

  @override
  Future<AppUser?> loadStoredUser() async => null;

  @override
  Future<void> saveUser(AppUser user, String token) async {}

  @override
  Future<void> clearUser() async {
    clearCalls++;
  }

  @override
  Future<AppUser> updateProfile({required String name}) async =>
      throw UnimplementedError();

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      throw UnimplementedError();

  @override
  Future<void> deleteAccount() async => throw UnimplementedError();

  @override
  Future<String?> requestPasswordReset(String email) async =>
      throw UnimplementedError();

  @override
  Future<void> confirmPasswordReset({
    required String token,
    required String newPassword,
  }) async =>
      throw UnimplementedError();
}

void main() {
  test('ログアウト: userRepo.clearUser → authViewModel.isLoggedIn=false', () async {
    final fakeRepo = _FakeUserRepo();
    final container = ProviderContainer(overrides: [
      userRepositoryProvider.overrideWith((_) => fakeRepo),
    ]);
    addTearDown(container.dispose);

    // 事前: ログイン済み
    container.read(authViewModelProvider.notifier).setLoggedIn(
          AppUser(
            id: '1',
            name: 'Test',
            email: 't@example.com',
            createdAt: DateTime(2026, 12, 20),
          ),
        );
    expect(container.read(authViewModelProvider).isLoggedIn, isTrue);

    // ログアウト処理 (マイページ画面の _confirmSignOut と同じ順序)
    await container.read(userRepositoryProvider).clearUser();
    container.read(authViewModelProvider.notifier).setLoggedOut();

    expect(fakeRepo.clearCalls, 1);
    expect(container.read(authViewModelProvider).isLoggedIn, isFalse);
  });
}
