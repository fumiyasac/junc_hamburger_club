import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/services/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../providers/providers.dart';

/// パスワードリセット画面。
///
/// 2 段階フォーム (ログイン画面 "パスワードを忘れた方" から遷移):
///   step1 request: email → `POST /auth/password-reset/request` → token 発行
///   step2 confirm: token + 新パスワード → `POST /auth/password-reset/confirm`
///
/// サーバが demo mode (SMTP_ENABLED!=true) のとき、request レスポンスの
/// `resetToken` を直接画面に表示して confirm 入力欄にプレフィルする。
/// 本番相当では「メール送信しました」の案内のみでメールから URL を踏む形。
enum _ResetStep { request, confirm }

class PasswordResetScreen extends ConsumerStatefulWidget {
  const PasswordResetScreen({super.key});

  @override
  ConsumerState<PasswordResetScreen> createState() =>
      _PasswordResetScreenState();
}

class _PasswordResetScreenState extends ConsumerState<PasswordResetScreen> {
  final _emailController = TextEditingController();
  final _tokenController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _ResetStep _step = _ResetStep.request;
  bool _loading = false;
  String? _error;
  String? _message;
  bool _obscure = true;

  @override
  void dispose() {
    _emailController.dispose();
    _tokenController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _requestReset() async {
    final email = _emailController.text.trim();
    if (!email.contains('@')) {
      setState(() => _error = 'メールアドレスを正しく入力してください');
      return;
    }
    setState(() { _loading = true; _error = null; _message = null; });
    try {
      final token = await ref.read(userRepositoryProvider).requestPasswordReset(email);
      if (!mounted) return;
      setState(() {
        _step = _ResetStep.confirm;
        if (token != null) {
          _tokenController.text = token;
          _message = 'リセット用トークンを発行しました。下の欄に新しいパスワードを入力してください。';
        } else {
          _message = 'リセット手順をメールで送信しました。メールに記載のトークンを下の欄に貼り付けてください。';
        }
      });
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _confirmReset() async {
    final token = _tokenController.text.trim();
    final newPw = _newPasswordController.text;
    if (token.isEmpty) {
      setState(() => _error = 'リセットトークンを入力してください');
      return;
    }
    if (newPw.length < 8) {
      setState(() => _error = '新しいパスワードは 8 文字以上で入力してください');
      return;
    }
    if (newPw != _confirmPasswordController.text) {
      setState(() => _error = '新しいパスワードが一致しません');
      return;
    }
    setState(() { _loading = true; _error = null; _message = null; });
    try {
      await ref.read(userRepositoryProvider).confirmPasswordReset(
            token: token,
            newPassword: newPw,
          );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('パスワードを更新しました。新しいパスワードでログインしてください。'),
          backgroundColor: AppColors.primary,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
      context.go('/register');
    } on PasswordResetTokenExpiredException catch (e) {
      setState(() => _error = e.message);
    } on PasswordResetTokenInvalidException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isRequest = _step == _ResetStep.request;
    return Scaffold(
      appBar: AppBar(
        title: const Text('パスワードリセット'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/register'),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                isRequest ? 'メールアドレスを入力' : '新しいパスワードを設定',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                isRequest
                    ? 'ご登録のメールアドレス宛にリセット手順を送ります。'
                    : '発行したトークンと新しいパスワードを入力してください。',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 20),

              if (_message != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _message!,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                const SizedBox(height: 12),
              ],

              if (isRequest) ...[
                _Field(
                  label: 'メールアドレス',
                  controller: _emailController,
                  icon: Icons.email_rounded,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [
                    AutofillHints.username,
                    AutofillHints.email,
                  ],
                  identifier: 'password_reset_email',
                ),
                const SizedBox(height: 20),
                _SubmitButton(
                  label: _loading ? '送信中...' : 'リセット手順を送る',
                  onPressed: _loading ? null : _requestReset,
                ),
              ] else ...[
                _Field(
                  label: 'リセットトークン',
                  controller: _tokenController,
                  icon: Icons.vpn_key_rounded,
                  identifier: 'password_reset_token',
                ),
                const SizedBox(height: 12),
                _Field(
                  label: '新しいパスワード (8 文字以上)',
                  controller: _newPasswordController,
                  icon: Icons.lock_rounded,
                  obscure: _obscure,
                  onToggleObscure: () => setState(() => _obscure = !_obscure),
                  autofillHints: const [AutofillHints.newPassword],
                  identifier: 'password_reset_new_password',
                ),
                const SizedBox(height: 12),
                _Field(
                  label: '新しいパスワード (確認)',
                  controller: _confirmPasswordController,
                  icon: Icons.lock_outline_rounded,
                  obscure: _obscure,
                  onToggleObscure: () => setState(() => _obscure = !_obscure),
                  autofillHints: const [AutofillHints.newPassword],
                  identifier: 'password_reset_confirm_password',
                ),
                const SizedBox(height: 20),
                _SubmitButton(
                  label: _loading ? '更新中...' : 'パスワードを更新',
                  onPressed: _loading ? null : _confirmReset,
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _loading
                      ? null
                      : () => setState(() {
                            _step = _ResetStep.request;
                            _message = null;
                            _error = null;
                          }),
                  child: const Text('メールアドレス入力に戻る'),
                ),
              ],

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: AppColors.error, size: 18),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: AppColors.error,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final String label;
  final TextEditingController controller;
  final IconData icon;
  final bool obscure;
  final VoidCallback? onToggleObscure;
  final TextInputType? keyboardType;
  final List<String>? autofillHints;
  final String? identifier;

  const _Field({
    required this.label,
    required this.controller,
    required this.icon,
    this.obscure = false,
    this.onToggleObscure,
    this.keyboardType,
    this.autofillHints,
    this.identifier,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final field = TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      autofillHints: autofillHints,
      autocorrect: false,
      enableSuggestions: false,
      textCapitalization: TextCapitalization.none,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon:
            Icon(icon, color: cs.onSurface.withValues(alpha: 0.45), size: 20),
        suffixIcon: onToggleObscure == null
            ? null
            : IconButton(
                icon: Icon(
                  obscure
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  color: cs.onSurface.withValues(alpha: 0.45),
                  size: 20,
                ),
                onPressed: onToggleObscure,
              ),
      ),
    );
    return identifier == null
        ? field
        : Semantics(identifier: identifier, child: field);
  }
}

class _SubmitButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;

  const _SubmitButton({required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: ElevatedButton(
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}
