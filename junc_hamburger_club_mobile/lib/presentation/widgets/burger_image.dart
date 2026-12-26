import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

import '../../core/constants/api_constants.dart';

/// バーガー画像を表示するラッパー。
///
/// 解決順:
///   1. `http(s)://...`     → そのまま CachedNetworkImage
///   2. `/burgers/N.jpg`    → `ApiConstants.imageBaseUrl` を prefix した
///                            webfront の静的配信 URL を CachedNetworkImage
///   3. `assets/...`        → Image.asset (Flutter アセット)
///   4. null / 空 / 失敗    → 絵文字プレースホルダ
class BurgerImage extends StatelessWidget {
  final String? imageUrl;
  final BoxFit fit;
  final double? width;
  final double? height;
  final double placeholderFontSize;

  const BurgerImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.cover,
    this.width,
    this.height,
    this.placeholderFontSize = 32,
  });

  String? _resolve(String raw) {
    if (raw.isEmpty) return null;
    if (raw.startsWith('http://') || raw.startsWith('https://')) return raw;
    // API レスポンス形式: `/burgers/N.jpg` → webfront の静的配信 URL に展開
    if (raw.startsWith('/')) return '${ApiConstants.imageBaseUrl}$raw';
    return null; // assets/... はネットワーク解決しない
  }

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) return _placeholder(context);

    final networkUrl = _resolve(imageUrl!);
    if (networkUrl != null) {
      return CachedNetworkImage(
        imageUrl: networkUrl,
        fit: fit,
        width: width,
        height: height,
        placeholder: (_, __) => _shimmer(context),
        errorWidget: (_, __, ___) => _placeholder(context),
      );
    }
    return Image.asset(
      imageUrl!,
      fit: fit,
      width: width,
      height: height,
      errorBuilder: (_, __, ___) => _placeholder(context),
    );
  }

  Widget _shimmer(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Shimmer.fromColors(
      baseColor: cs.surfaceContainerHighest,
      highlightColor: cs.surfaceContainer,
      child: Container(color: cs.surface),
    );
  }

  Widget _placeholder(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      width: width,
      height: height,
      color: cs.surfaceContainerHighest,
      child: Center(
        child: Text('🍔', style: TextStyle(fontSize: placeholderFontSize)),
      ),
    );
  }
}
