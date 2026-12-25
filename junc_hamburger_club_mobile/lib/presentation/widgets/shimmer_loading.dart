import 'package:material_ui/material_ui.dart';
import 'package:shimmer/shimmer.dart';

/// Shimmer のベース色とハイライト色を Brightness に応じて切り替える。
/// ダークモードで Colors.grey[300]/[100] のまま使うと、暗い背景上で
/// プレースホルダが白く浮いて見える。
({Color base, Color highlight, Color placeholder}) _shimmerColors(
  BuildContext context,
) {
  final isDark = Theme.of(context).brightness == Brightness.dark;
  if (isDark) {
    return (
      base: Colors.grey[800]!,
      highlight: Colors.grey[700]!,
      placeholder: Colors.grey[850]!,
    );
  }
  return (
    base: Colors.grey[300]!,
    highlight: Colors.grey[100]!,
    placeholder: Colors.white,
  );
}

class ShimmerBox extends StatelessWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerBox({
    super.key,
    required this.width,
    required this.height,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    final c = _shimmerColors(context);
    return Shimmer.fromColors(
      baseColor: c.base,
      highlightColor: c.highlight,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: c.placeholder,
          borderRadius: BorderRadius.circular(borderRadius),
        ),
      ),
    );
  }
}

class BurgerCardShimmer extends StatelessWidget {
  const BurgerCardShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final c = _shimmerColors(context);
    return Shimmer.fromColors(
      baseColor: c.base,
      highlightColor: c.highlight,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: Container(
                height: 130,
                color: c.placeholder,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 12,
                    width: 60,
                    decoration: BoxDecoration(
                      color: c.placeholder,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 14,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: c.placeholder,
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Container(
                    height: 14,
                    width: 100,
                    decoration: BoxDecoration(
                      color: c.placeholder,
                      borderRadius: BorderRadius.circular(7),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Container(
                        height: 18,
                        width: 60,
                        decoration: BoxDecoration(
                          color: c.placeholder,
                          borderRadius: BorderRadius.circular(9),
                        ),
                      ),
                      Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: c.placeholder,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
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

class BurgerCardHorizontalShimmer extends StatelessWidget {
  const BurgerCardHorizontalShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    final c = _shimmerColors(context);
    return Shimmer.fromColors(
      baseColor: c.base,
      highlightColor: c.highlight,
      child: Container(
        width: 180,
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(20),
              ),
              child: Container(height: 120, color: c.placeholder),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 14,
                    color: c.placeholder,
                    margin: const EdgeInsets.only(bottom: 4),
                  ),
                  Container(height: 14, width: 80, color: c.placeholder),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
