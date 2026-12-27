import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';

/// ヘルプ・お問い合わせ画面。
///
/// サーバー通信は行わず、FAQ (ExpansionTile) と静的な会社情報 /
/// プライバシー / 利用規約 / ライセンス表示だけを提供する。
/// お問い合わせはメール本文テンプレをクリップボードにコピーする UX で、
/// mailto URL を外部に飛ばす方式は iOS / Android の設定に依存するので採用しない。
class SupportScreen extends StatelessWidget {
  const SupportScreen({super.key});

  static const _contactEmail = 'support@junc-hamburger.example';

  static const List<_Faq> _faqs = [
    _Faq(
      q: '注文確定後にキャンセルできますか?',
      a: 'ステータスが「注文受付」のあいだは店舗から取り消しができる場合があります。注文番号を添えてお問い合わせください。',
    ),
    _Faq(
      q: '受け取り時刻を過ぎてしまいました',
      a: '営業時間内であればお早めに店舗へお越しください。長時間経過した場合は再度ご注文いただく必要があります。',
    ),
    _Faq(
      q: '支払い方法を教えてください',
      a: '店舗受け取り時のお支払いとなります。現金 / 主要クレジットカード / 電子マネーに対応しています。',
    ),
    _Faq(
      q: 'アカウントを削除したい',
      a: 'マイページ → プロフィール編集 → ページ下部の「アカウント削除」から手続きできます。削除は取り消せません。',
    ),
    _Faq(
      q: '通知が来ません',
      a: 'ステータス変化の通知はアプリをフォアグラウンドで開いているときに表示されます。バックグラウンド通知は今後対応予定です。',
    ),
  ];

  Future<void> _copyEmail(BuildContext context) async {
    await Clipboard.setData(const ClipboardData(text: _contactEmail));
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('サポート用メールアドレスをコピーしました'),
        backgroundColor: AppColors.primary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ヘルプ・お問い合わせ'),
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
              title: '❓ よくある質問',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _faqs
                    .map((f) => _FaqTile(faq: f))
                    .toList(growable: false),
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: '📮 お問い合わせ',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '上記で解決しない場合は、サポート窓口までメールでお問い合わせください。注文番号 (ある場合) と状況を添えていただくとスムーズです。',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.6,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.mail_outline_rounded,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: SelectableText(
                            _contactEmail,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                        IconButton(
                          tooltip: 'コピー',
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          onPressed: () => _copyEmail(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _SectionCard(
              title: 'ℹ️ 会社情報 / 規約',
              child: Column(
                children: [
                  const _InfoTile(
                    label: '運営会社',
                    value: 'JUNC Hamburger Club 株式会社',
                  ),
                  const _InfoTile(label: '所在地', value: '東京都中央区 (サンプル)'),
                  const _InfoTile(
                    label: 'アプリバージョン',
                    value: '1.0.0+1',
                  ),
                  const SizedBox(height: 4),
                  _LinkTile(
                    icon: Icons.policy_outlined,
                    label: 'プライバシーポリシー',
                    onTap: () => _showStaticDoc(
                      context,
                      'プライバシーポリシー',
                      _privacyPolicy,
                    ),
                  ),
                  _LinkTile(
                    icon: Icons.gavel_rounded,
                    label: '利用規約',
                    onTap: () => _showStaticDoc(
                      context,
                      '利用規約',
                      _termsOfService,
                    ),
                  ),
                  _LinkTile(
                    icon: Icons.book_outlined,
                    label: 'オープンソースライセンス',
                    // Flutter 標準 `showLicensePage` は Material 既定の
                    // デザインでアプリと馴染まない + LicenseRegistry に
                    // 同名 package が複数登録されていると GlobalKey 衝突で
                    // 落ちる既知バグがあるため、自前の LicensesScreen に
                    // ルーティングする。
                    onTap: () => context.push('/licenses'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showStaticDoc(BuildContext context, String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.75,
        maxChildSize: 0.95,
        minChildSize: 0.4,
        builder: (ctx, scrollController) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(ctx).textTheme.titleMedium,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const Divider(height: 16),
              Expanded(
                child: SingleChildScrollView(
                  controller: scrollController,
                  child: Text(
                    body,
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                          height: 1.7,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Faq {
  final String q;
  final String a;
  const _Faq({required this.q, required this.a});
}

class _FaqTile extends StatelessWidget {
  final _Faq faq;
  const _FaqTile({required this.faq});

  @override
  Widget build(BuildContext context) {
    return Theme(
      // ExpansionTile のデフォルト divider を抑える
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        title: Text(
          faq.q,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              faq.a,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.6,
                  ),
            ),
          ),
        ],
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

class _InfoTile extends StatelessWidget {
  final String label;
  final String value;

  const _InfoTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              value,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _LinkTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  const _LinkTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Icon(icon, color: cs.onSurfaceVariant),
      title: Text(label),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: cs.onSurface.withValues(alpha: 0.45),
      ),
      onTap: onTap,
    );
  }
}

// ── 静的ドキュメント (デモ用のプレースホルダ) ─────────────────────
const _privacyPolicy = '''
JUNC Hamburger Club プライバシーポリシー (サンプル)

1. 取得する情報
本アプリでは、アカウント登録時に入力いただいた氏名・メールアドレス、
ならびに注文履歴・端末情報を取得します。

2. 利用目的
取得した情報は、ご注文の受付・履歴管理・サポート対応・サービス改善のために
のみ利用します。マーケティング目的での第三者提供は行いません。

3. 情報の管理
取得した情報は適切に管理し、法令で定める場合を除き第三者に提供しません。
ユーザー認証に関する機密情報は、OS のセキュア領域 (Keychain / Keystore)
に保存します。

4. アクセスログ
サービス改善のため、サーバーアクセスログを一定期間保存します。

5. 本ポリシーの変更
本ポリシーは予告なく変更される場合があります。重要な変更がある場合は、
アプリ内でお知らせします。

これはサンプルです。本番配布前に法務確認を経て更新してください。
''';

const _termsOfService = '''
JUNC Hamburger Club 利用規約 (サンプル)

第1条 (適用)
本規約は、本アプリの利用に関する一切の関係に適用されます。

第2条 (利用登録)
利用希望者は、本規約に同意したうえで、所定の方法により利用登録を
申請するものとします。

第3条 (禁止事項)
以下の行為を禁止します。
 - 法令又は公序良俗に違反する行為
 - 犯罪行為に関連する行為
 - 本サービスの運営を妨害するおそれのある行為
 - 他のユーザーに成りすます行為

第4条 (本サービスの提供の停止等)
当方は、本サービスの提供を停止又は中断することができるものとし、
これによってユーザーに生じたいかなる不利益又は損害についても、
一切の責任を負わないものとします。

第5条 (利用制限および登録抹消)
ユーザーが本規約のいずれかの条項に違反した場合には、当方は予告なく、
当該ユーザーの登録を抹消することができるものとします。

これはサンプルです。本番配布前に法務確認を経て更新してください。
''';
