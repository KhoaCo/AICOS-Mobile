import 'package:flutter/material.dart';

import '../../controllers/create_order_controller.dart';
import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import 'product_card.dart';

class ProductCatalog extends StatelessWidget {
  const ProductCatalog({
    required this.controller,
    required this.searchController,
    required this.onProductSelected,
    super.key,
  });

  final CreateOrderController controller;
  final TextEditingController searchController;
  final ValueChanged<Product> onProductSelected;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
        child: SizedBox(
          height: 40,
          child: TextField(
            controller: searchController,
            onChanged: controller.setQuery,
            decoration: InputDecoration(
              hintText: 'Tìm tên món (Phin sữa, Trà sen, Bạc xỉu...)',
              prefixIcon: const Icon(Icons.search, size: 19),
              suffixIcon: searchController.text.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xóa tìm kiếm món',
                      onPressed: () {
                        searchController.clear();
                        controller.setQuery('');
                      },
                      icon: const Icon(Icons.cancel, size: 17),
                    ),
              filled: true,
              fillColor: AppColors.surfaceContainerLow,
              contentPadding: EdgeInsets.zero,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ),
      ),
      SizedBox(
        height: 39,
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          scrollDirection: Axis.horizontal,
          itemCount: ProductCategory.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: 6),
          itemBuilder: (context, index) {
            final category = ProductCategory.values[index];
            return ChoiceChip(
              selected: controller.category == category,
              onSelected: (_) => controller.setCategory(category),
              label: Text(category.label, style: const TextStyle(fontSize: 10)),
            );
          },
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 6),
        child: Row(
          children: [
            Expanded(
              child: Text(
                'Hiển thị ${controller.filteredProducts.length} món',
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 10,
                ),
              ),
            ),
            const Row(
              children: [
                Icon(Icons.bolt, color: AppColors.secondary, size: 14),
                SizedBox(width: 3),
                Text(
                  'Gọi nhanh 1 chạm',
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      Expanded(
        child: controller.filteredProducts.isEmpty
            ? const _EmptyProducts()
            : ListView.separated(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: EdgeInsets.fromLTRB(
                  14,
                  0,
                  14,
                  controller.cart.isEmpty ? 18 : 92,
                ),
                itemCount: controller.filteredProducts.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final product = controller.filteredProducts[index];
                  return ProductCard(
                    product: product,
                    onAdd: () => onProductSelected(product),
                  );
                },
              ),
      ),
    ],
  );
}

class _EmptyProducts extends StatelessWidget {
  const _EmptyProducts();

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.search_off, color: AppColors.outline, size: 36),
        SizedBox(height: 8),
        Text(
          'Không tìm thấy món phù hợp',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        SizedBox(height: 3),
        Text(
          'Thử tìm bằng từ khóa khác hoặc đổi danh mục',
          style: TextStyle(color: AppColors.outline, fontSize: 10),
        ),
      ],
    ),
  );
}
