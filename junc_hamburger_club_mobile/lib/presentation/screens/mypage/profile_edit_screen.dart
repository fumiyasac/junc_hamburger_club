import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/providers.dart';
import '../../../viewmodels/auth_viewmodel.dart';

const _deleteConfirmPhrase = 'DELETE';

/// プロフィール編集画面。
///
/// - 名前変更: PUT /users/me (name) → authViewModel.setLoggedIn で画面側 user を差し替え
/// - パスワード変更: PUT /users/me/password (currentPassword, newPassword)
///
/// エラーは `ApiException` サブクラスで分岐し、
/// `ValidationFailedException` は issues 配列をそのまま列挙して表示する。
class ProfileEditScreen extends ConsumerStatefulWidget {
  const ProfileEditScreen({super.key});

  @override
  ConsumerState<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends ConsumerState<ProfileEditScreen> {
  final _nameController = TextEditingController();
  final _currentPwController = TextEditingController();
  final _newPwController = TextEditingController();
  final _confirmPwController = TextEditingController();

  bool _savingName = false;
  bool _changingPw = false;
  bool _deleting = false;
  String? _nameError;
  String? _pwError;
  String? _deleteError;

  @override
  void initState() {
    super.initState();
    final user = ref.read(authViewModelProvider).user;
    _nameController.text = user?.name ?? '';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _currentPwController.dispose();
    _newPwController.dispose();
    _confirmPwController.dispose();
    super.dispose();
  }

  Future<void> _saveName() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = '名前を入力してください');
      return;
    }
    setState(() {
      _savingName = true;
      _nameError = null;
    });
    try {
      final updated = await ref
          .read(userRepositoryProvider)
          .updateProfile(name: name);
      if (!mounted) return;
      ref.read(authViewModelProvider.notifier).setLoggedIn(updated);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('名前を更新しました ✅'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _nameError = _mapNameError(e));
    } catch (e) {
      if (!mounted) return;
      setState(() => _nameError = e.toString());
    } finally {
      if (mounted) setState(() => _savingName = false);
    }
  }

  Future<void> _changePassword() async {
    final current = _currentPwController.text;
    final next = _newPwController.text;
    final confirm = _confirmPwController.text;
    if (current.isEmpty) {
      setState(() => _pwError = '現在のパスワードを入力してください');
      return;
    }
    if (next.length < 8) {
      setState(() => _pwError = '新しいパスワードは 8 文字以上で入力してください');
      return;
    }
    if (next != confirm) {
      setState(() => _pwError = '新しいパスワードと確認用が一致しません');
      return;
    }
    setState(() {
      _changingPw = true;
      _pwError = null;
    });
    try {
      await ref.read(userRepositoryProvider).changePassword(
            currentPassword: current,
            newPassword: next,
          );
      if (!mounted) return;
      _currentPwController.clear();
      _newPwController.clear();
      _confirmPwController.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('パスワードを変更しました ✅'),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _pwError = _mapPasswordError(e));
    } catch (e) {
      if (!mounted) return;
      setState(() => _pwError = e.toString());
    } finally {
      if (mounted) setState(() => _changingPw = false);
    }
  }

  String _mapNameError(ApiException e) => switch (e) {
        ValidationFailedException() => '入力値が不正です (${e.issues.length} 件)',
        _ => e.message.isEmpty ? e.code : e.message,
      };

  String _mapPasswordError(ApiException e) => switch (e) {
        ValidationFailedException() => '入力値が不正です (${e.issues.length} 件)',
        // backend は不一致で 400 VALIDATION_FAILED または 401 を返すが、
        // 実装都合で「現在のパスワードが違う」をそのまま文言にフォールバック
        _ => e.message.isNotEmpty ? e.message : e.code,
      };

  Future<void> _confirmAndDelete() async {
    // 2 段階確認: ダイアログで「DELETE」と入力しないと押せない
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final controller = TextEditingController();
        return StatefulBuilder(
          builder: (ctx, setStateDialog) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Text('アカウントを削除しますか?'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'この操作は取り消せません。カート / 進行中の注文は失われ、履歴へのアクセスもできなくなります。',
                ),
                const SizedBox(height: 12),
                const Text(
                  '削除するには下のフィールドに「DELETE」と入力してください。',
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(hintText: 'DELETE'),
                  onChanged: (_) => setStateDialog(() {}),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('キャンセル'),
              ),
              ElevatedButton(
                style:
                    ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                onPressed: controller.text.trim() == _deleteConfirmPhrase
                    ? () => Navigator.pop(ctx, true)
                    : null,
                child: const Text('削除する'),
              ),
            ],
          ),
        );
      },
    );
    if (confirmed != true) return;
    if (!mounted) return;

    setState(() {
      _deleting = true;
      _deleteError = null;
    });
    try {
      await ref.read(userRepositoryProvider).deleteAccount();
      // サーバー側は既にセッション失効。ローカルのトークン / ユーザーキャッシュも消す
      await ref.read(userRepositoryProvider).clearUser();
      if (!mounted) return;
      ref.read(authViewModelProvider.notifier).setLoggedOut();
      // routerProvider の redirect が /onboarding に戻す
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('アカウントを削除しました'),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _deleteError =
          e.message.isNotEmpty ? e.message : 'アカウント削除に失敗しました');
    } catch (e) {
      if (!mounted) return;
      setState(() => _deleteError = 'アカウント削除に失敗しました');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('プロフィール編集'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _SectionCard(
              title: '👤 名前',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      labelText: '表示名',
                    ),
                  ),
                  if (_nameError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _nameError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                          ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: _savingName ? null : _saveName,
                      child: _savingName
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('名前を保存'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SectionCard(
              title: '🔑 パスワード変更',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _currentPwController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '現在のパスワード',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _newPwController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '新しいパスワード (8 文字以上)',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _confirmPwController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: '新しいパスワード (確認)',
                    ),
                  ),
                  if (_pwError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _pwError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                          ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      onPressed: _changingPw ? null : _changePassword,
                      child: _changingPw
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('パスワードを変更'),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            _SectionCard(
              title: '⚠️ アカウント削除',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'アカウントを削除すると、カート / 進行中の注文は失われ、履歴へのアクセスもできなくなります。この操作は取り消せません。',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  if (_deleteError != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _deleteError!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppColors.error,
                          ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: _deleting ? null : _confirmAndDelete,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.error,
                        side: const BorderSide(color: AppColors.error),
                      ),
                      icon: _deleting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.delete_forever_rounded),
                      label: const Text('アカウントを削除'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final Widget child;

  const _SectionCard({required this.title, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
