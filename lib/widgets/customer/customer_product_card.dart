import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'product_thumb.dart';

/// Menu row: picture, name, price and a round "+" button. Unavailable products are dimmed with a text badge (not
/// colour alone) and cannot be added.
class CustomerProductCard extends StatelessWidget {
  const CustomerProductCard({
    required this.product,
    required this.onOpen,
    super.key,
  });
  final Product product;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final available = product.available;
    return Semantics(
      button: available,
      label:
          '${product.name}, ${formatVnd(product.price)}${available ? '' : ', tạm hết'}',
      excludeSemantics: true,
      child: Opacity(
        opacity: available ? 1 : .6,
        child: Material(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            key: ValueKey('product-${product.id}'),
            borderRadius: BorderRadius.circular(16),
            onTap: available ? onOpen : null,
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.surfaceContainerHighest),
              ),
              child: Row(
                children: [
                  ProductThumb(product: product, size: 72),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          product.name,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.25,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          formatVnd(product.price),
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontFamily: 'SpaceGrotesk',
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (!available)
                          Container(
                            margin: const EdgeInsets.only(top: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.errorContainer,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Tạm hết',
                              style: TextStyle(
                                color: AppColors.onErrorContainer,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: available
                        ? 'Chọn ${product.name}'
                        : '${product.name} tạm hết',
                    onPressed: available ? onOpen : null,
                    constraints: const BoxConstraints.tightFor(
                      width: 48,
                      height: 48,
                    ),
                    icon: Icon(available ? Icons.add : Icons.block),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Vertical card for the "Món nổi bật" strip on Home.
/// The name of the group a drink belongs to (the shop's own name for it, else the built-in one), or null when it has none.
String? _group(Product product) {
  final name = product.categoryName?.trim();
  if (name != null && name.isNotEmpty) return name;
  return switch (product.category) {
    ProductCategory.all || ProductCategory.other => null,
    final c => c.label,
  };
}

class CustomerFeaturedCard extends StatelessWidget {
  const CustomerFeaturedCard({
    required this.product,
    required this.onOpen,
    super.key,
  });
  final Product product;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      key: ValueKey('featured-${product.id}'),
      borderRadius: BorderRadius.circular(16),
      onTap: product.available ? onOpen : null,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.surfaceContainerHighest),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ProductThumb(
              product: product,
              size: 104,
              width: double.infinity,
              radius: 12,
            ),
            const SizedBox(height: 8),
            Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
            if (_group(product) case final group?) ...[
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  group,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.onSurfaceVariant,
                    fontSize: 11.5,
                  ),
                ),
              ),
            ],
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      formatVnd(product.price),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                if (product.available)
                  // A cue that the card is for choosing a drink; the tap (on the whole card) opens the drink to pick its options.
                  const ExcludeSemantics(
                    child: DecoratedBox(
                      key: ValueKey('featured-plus'),
                      decoration: BoxDecoration(
                        color: AppColors.primaryContainer,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox(
                        width: 30,
                        height: 30,
                        child: Icon(
                          Icons.add,
                          size: 20,
                          color: AppColors.onPrimary,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}
