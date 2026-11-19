import 'package:flutter/material.dart';

import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'customer_product_tile.dart';

/// Category chips of the customer menu ("Tất cả" first).
class CustomerCategoryChips extends StatelessWidget {
  const CustomerCategoryChips({
    required this.categories,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final List<String> categories;
  final String? selected;
  final ValueChanged<String?> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: ListView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      children: [
        for (final name in [null, ...categories])
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(name ?? 'Tất cả'),
              selected: selected == name,
              showCheckmark: false,
              selectedColor: AppColors.primaryContainer,
              labelStyle: TextStyle(
                color: selected == name
                    ? Colors.white
                    : AppColors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
              onSelected: (_) => onSelected(name),
            ),
          ),
      ],
    ),
  );
}

/// A horizontal strip of drinks: "Món bán chạy" or "Gợi ý cho bạn".
class CustomerProductStrip extends StatelessWidget {
  const CustomerProductStrip({
    required this.products,
    required this.caption,
    required this.onTap,
    super.key,
  });

  final List<Product> products;
  final String Function(Product) caption;
  final ValueChanged<Product> onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 184,
    child: ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      itemCount: products.length,
      separatorBuilder: (_, _) => const SizedBox(width: 10),
      itemBuilder: (context, i) {
        final p = products[i];
        return SizedBox(
          width: 132,
          child: Material(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: p.available ? () => onTap(p) : null,
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.surfaceContainerHighest),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CustomerProductImage(product: p, size: 58),
                    const SizedBox(height: 8),
                    Text(
                      p.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      caption(p),
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    ),
                    Text(
                      formatVnd(p.price),
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// The bar above the bottom edge once something is in the cart.
class CustomerCartBar extends StatelessWidget {
  const CustomerCartBar({
    required this.count,
    required this.total,
    required this.onOpen,
    super.key,
  });

  final int count;
  final int total;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Material(
        color: AppColors.primaryContainer,
        borderRadius: BorderRadius.circular(16),
        elevation: 4,
        child: InkWell(
          key: const Key('cart-bar'),
          borderRadius: BorderRadius.circular(16),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Badge(
                  label: Text('$count'),
                  child: const Icon(
                    Icons.shopping_bag_outlined,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Text(
                    'Xem giỏ hàng',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                ),
                Text(
                  formatVnd(total),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
