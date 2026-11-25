import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';

/// Product picture: the network image when the catalog provides [Product.imageUrl], otherwise a warm tile with the
/// product's emoji. Fixtures carry no photos, so the tile is what the Demo shows.
class ProductThumb extends StatelessWidget {
  const ProductThumb({
    required this.product,
    this.size = 72,
    this.radius = 14,
    this.width,
    super.key,
  });
  final Product product;
  final double size, radius;

  /// Optional wider tile (defaults to a square of [size]).
  final double? width;

  static Color tint(ProductCategory category) => switch (category) {
    ProductCategory.coffee => const Color(0xFFEAD7C4),
    ProductCategory.tea => const Color(0xFFFFE0C2),
    ProductCategory.freeze => const Color(0xFFE6DDF1),
    ProductCategory.juice => const Color(0xFFD9ECD3),
    _ => const Color(0xFFF3E6D6),
  };

  @override
  Widget build(BuildContext context) {
    final base = tint(product.category);
    final emoji = Text(product.icon, style: TextStyle(fontSize: size * .5));
    final url = product.imageUrl;
    return Container(
      width: width ?? size,
      height: size,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [base, Color.lerp(base, Colors.white, .55)!],
        ),
      ),
      child: url == null
          ? emoji
          : Image.network(
              url,
              width: width ?? size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => emoji,
            ),
    );
  }
}
