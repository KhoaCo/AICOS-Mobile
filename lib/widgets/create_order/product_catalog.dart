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
    required this.onRetry,
    this.header,
    super.key,
  });

  final CreateOrderController controller;
  final TextEditingController searchController;
  final ValueChanged<Product> onProductSelected;
  final VoidCallback onRetry;
  final Widget? header;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
    slivers: [
      if (header != null) SliverToBoxAdapter(child: header),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 9, 14, 7),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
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
      ),
      SliverToBoxAdapter(
        child: SizedBox(
          height: 25 + MediaQuery.textScalerOf(context).scale(14),
          child: ListView.separated(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            scrollDirection: Axis.horizontal,
            itemCount: controller.usesBackendCategories
                ? controller.backendCategories.length + 1
                : ProductCategory.values.length,
            separatorBuilder: (_, _) => const SizedBox(width: 6),
            itemBuilder: (context, index) {
              if (controller.usesBackendCategories) {
                final entries = controller.backendCategories.entries.toList();
                final id = index == 0 ? null : entries[index - 1].key;
                return ChoiceChip(
                  selected: controller.backendCategoryId == id,
                  onSelected: (_) => controller.setBackendCategory(id),
                  label: Text(
                    index == 0 ? 'Tất cả' : entries[index - 1].value,
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              }
              final category = ProductCategory.values[index];
              return ChoiceChip(
                selected: controller.category == category,
                onSelected: (_) => controller.setCategory(category),
                label: Text(
                  category.label,
                  style: const TextStyle(fontSize: 10),
                ),
              );
            },
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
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
      ),
      if (controller.isLoading && !controller.hasCatalogProducts)
        const SliverFillRemaining(
          hasScrollBody: false,
          child: _CatalogLoadingState(),
        )
      else if (controller.loadError != null && !controller.hasCatalogProducts)
        SliverFillRemaining(
          hasScrollBody: false,
          child: _CatalogErrorState(
            message: controller.loadError!,
            onRetry: onRetry,
          ),
        )
      else if (controller.filteredProducts.isEmpty)
        const SliverFillRemaining(hasScrollBody: false, child: _EmptyProducts())
      else
        SliverPadding(
          padding: EdgeInsets.fromLTRB(
            14,
            0,
            14,
            controller.cart.isEmpty ? 18 : 92,
          ),
          sliver: SliverList.separated(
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

class _CatalogLoadingState extends StatelessWidget {
  const _CatalogLoadingState();

  @override
  Widget build(BuildContext context) => const Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircularProgressIndicator(),
        SizedBox(height: 10),
        Text('Đang tải menu...'),
      ],
    ),
  );
}

class _CatalogErrorState extends StatelessWidget {
  const _CatalogErrorState({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.cloud_off_outlined,
            size: 38,
            color: AppColors.outline,
          ),
          const SizedBox(height: 8),
          Text(message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Thử lại'),
          ),
        ],
      ),
    ),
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
