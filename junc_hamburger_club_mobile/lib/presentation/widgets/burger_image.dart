import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// バーガー画像を表示するラッパー。
/// imageUrl が http(s) で始まる場合は CachedNetworkImage、それ以外は
/// アセットパス (assets/images/burgers/*.jpg) として Image.asset を使う。
/// null / 空文字時は絵文字プレースホルダを返す。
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

  bool get _isNetwork =>
      imageUrl != null &&
      (imageUrl!.startsWith('http://') || imageUrl!.startsWith('https://'));

  @override
  Widget build(BuildContext context) {
    if (imageUrl == null || imageUrl!.isEmpty) return _placeholder(context);

    if (_isNetwork) {
      return CachedNetworkImage(
        imageUrl: imageUrl!,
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
