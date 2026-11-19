import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

/// A drink on the customer menu: photo or icon, name, description, price and an add button ("Hết" when sold out).
class CustomerProductTile extends StatelessWidget {
  const CustomerProductTile({
    required this.product,
    required this.onTap,
    this.badge,
    super.key,
  });

  final Product product;
  final VoidCallback? onTap;

  /// "Bán chạy", "Bạn hay gọi"...
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final available = product.available;
    return Opacity(
      opacity: available ? 1 : .55,
      child: Material(
        color: AppColors.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: available ? onTap : null,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.surfaceContainerHighest),
            ),
            child: Row(
              children: [
                CustomerProductImage(product: product, size: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (badge != null) ...[
                        Text(
                          badge!,
                          style: const TextStyle(
                            color: AppColors.secondary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        product.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.onSurface,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        product.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.onSurfaceVariant,
                          fontSize: 12,
                          height: 16 / 12,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        formatVnd(product.price),
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontFamily: 'SpaceGrotesk',
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (available)
                  IconButton.filled(
                    tooltip: 'Chọn ${product.name}',
                    onPressed: onTap,
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.primaryContainer,
                    ),
                    icon: const Icon(Icons.add, size: 20),
                  )
                else
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.errorContainer,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'Hết',
                      style: TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The drink photo, or its icon on a warm square when there is no photo (or it fails to load).
class CustomerProductImage extends StatelessWidget {
  const CustomerProductImage({
    required this.product,
    this.size = 56,
    super.key,
  });

  final Product product;
  final double size;

  @override
  Widget build(BuildContext context) {
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.primaryFixed,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(product.icon, style: TextStyle(fontSize: size * .5)),
    );
    final url = product.imageUrl;
    if (url == null || url.isEmpty) return fallback;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => fallback,
      ),
    );
  }
}
