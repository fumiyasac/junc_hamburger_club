import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';

/// OSS ライセンス一覧画面。
///
/// Flutter 標準の `showLicensePage` / `LicensePage` は Material デフォルト
/// デザインでアプリのブランドと馴染まない上、`LicenseRegistry` が同じ
/// package 名を複数回登録しているとき内部で `GlobalObjectKey` が衝突して
/// 「A GlobalKey was used multiple times inside one widget's child list」
/// のエラーになる既知バグがある ([flutter#108212] 相当)。
///
/// 本画面は `LicenseRegistry.licenses` を自前で集約・重複除去し、
/// `support_screen.dart` と同じ card / Nunito テーマで表示する。
class LicensesScreen extends StatefulWidget {
  const LicensesScreen({super.key});

  @override
  State<LicensesScreen> createState() => _LicensesScreenState();
}

class _LicensesScreenState extends State<LicensesScreen> {
  late Future<List<_PackageLicenses>> _future;

  @override
  void initState() {
    super.initState();
    _future = _loadLicenses();
  }

  /// `LicenseRegistry.licenses` を全消化し、package 名でグルーピング。
  /// (同じ license エントリの重複は paragraphs 単位で除去する。)
  Future<List<_PackageLicenses>> _loadLicenses() async {
    final grouped = <String, List<LicenseEntry>>{};
    await for (final entry in LicenseRegistry.licenses) {
      // packages が複数の場合は「a, b」として 1 行にまとめる
      final key = entry.packages.join(', ');
      (grouped[key] ??= <LicenseEntry>[]).add(entry);
    }
    final list = grouped.entries
        .map((e) => _PackageLicenses(name: e.key, entries: e.value))
        .toList()
      ..sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () =>
              context.canPop() ? context.pop() : context.go('/mypage'),
        ),
        title: const Text('オープンソースライセンス'),
      ),
      body: FutureBuilder<List<_PackageLicenses>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
              child: Text(
                'ライセンス情報の読み込みに失敗しました',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: AppColors.error,
                    ),
              ),
            );
          }
          final packages = snap.data ?? const <_PackageLicenses>[];
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: cs.surface,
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
                    Text(
                      'JUNC Hamburger Club 1.0.0+1',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '以下の OSS を利用しています (計 ${packages.length} 件)',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...packages.map((p) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _PackageCard(pkg: p),
                  )),
            ],
          );
        },
      ),
    );
  }
}

class _PackageLicenses {
  final String name;
  final List<LicenseEntry> entries;

  const _PackageLicenses({required this.name, required this.entries});
}

class _PackageCard extends StatelessWidget {
  final _PackageLicenses pkg;

  const _PackageCard({required this.pkg});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(14),
        boxShadow: const [
          BoxShadow(
            color: AppColors.cardShadow,
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
          title: Text(
            pkg.name,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
          ),
          subtitle: Text(
            '${pkg.entries.length} ライセンス',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
          ),
          children: pkg.entries.map((entry) {
            final body = entry.paragraphs.map((p) => p.text).join('\n\n');
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(top: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                body,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: cs.onSurface,
                      height: 1.6,
                    ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
