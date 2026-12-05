import 'package:flutter/material.dart';

import '../../controllers/create_order_controller.dart';
import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../create_order/product_customization_sheet.dart';
import 'desktop_state_views.dart';

/// Menu with search, category filter and product tiles. The search text and category live in the cart controller (the one the phone app
/// uses), so they survive a resize. Demo uses the fixed categories; a server menu uses the Backend's own categories. While [enabled] is
/// false (an order whose answer is unknown) nothing can be added.
class PosMenuPanel extends StatefulWidget {
  const PosMenuPanel({required this.menu, this.enabled = true, super.key});
  final CreateOrderController menu;
  final bool enabled;

  @override
  State<PosMenuPanel> createState() => _PosMenuPanelState();
}

class _PosMenuPanelState extends State<PosMenuPanel> {
  late final TextEditingController _search = TextEditingController(
    text: widget.menu.query,
  );

  CreateOrderController get _menu => widget.menu;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _pick(Product product) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => ProductCustomizationSheet(
        product: product,
        allowedToppings: _menu.allowedToppings(product),
        onSave: (item) {
          if (_menu.addItem(item)) Navigator.pop(sheetContext);
        },
      ),
    );
  }

  /// A category as a pill: dark brown when chosen, outlined otherwise.
  Widget _categoryChip(
    Key key,
    String label,
    bool selected,
    VoidCallback onTap,
  ) => ChoiceChip(
    key: key,
    showCheckmark: false,
    selected: selected,
    selectedColor: AppColors.primaryContainer,
    backgroundColor: AppColors.surfaceContainerLowest,
    labelStyle: TextStyle(
      fontWeight: FontWeight.w700,
      color: selected ? Colors.white : AppColors.onSurface,
    ),
    label: Text(label),
    onSelected: (_) => onTap(),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _menu,
    builder: (context, _) {
      if (_menu.isLoading && !_menu.hasCatalogProducts) {
        return const DesktopMessageView(
          icon: Icons.hourglass_empty,
          title: 'Đang tải menu…',
          busy: true,
        );
      }
      if (_menu.loadError != null && !_menu.hasCatalogProducts) {
        return DesktopMessageView(
          icon: Icons.cloud_off_outlined,
          title: 'Chưa tải được menu',
          message: _menu.loadError,
          actionLabel: 'Thử lại',
          onAction: _menu.loadCatalog,
        );
      }
      final products = _menu.filteredProducts;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
            child: TextField(
              key: const Key('pos-search'),
              controller: _search,
              onChanged: _menu.setQuery,
              decoration: InputDecoration(
                hintText: 'Tìm món (ví dụ: Latte, Matcha, Bánh...)',
                prefixIcon: const Icon(Icons.search),
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tìm kiếm',
                        icon: const Icon(Icons.close),
                        onPressed: () {
                          _search.clear();
                          _menu.setQuery('');
                        },
                      ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              spacing: 6,
              runSpacing: 4,
              children: _menu.usesBackendCategories
                  ? [
                      _categoryChip(
                        const Key('pos-category-all'),
                        'Tất cả',
                        _menu.backendCategoryId == null,
                        () => _menu.setBackendCategory(null),
                      ),
                      for (final entry in _menu.backendCategories.entries)
                        _categoryChip(
                          Key('pos-category-${entry.key}'),
                          entry.value,
                          _menu.backendCategoryId == entry.key,
                          () => _menu.setBackendCategory(entry.key),
                        ),
                    ]
                  : [
                      for (final category in ProductCategory.values)
                        _categoryChip(
                          Key('pos-category-${category.name}'),
                          category.label,
                          _menu.category == category,
                          () => _menu.setCategory(category),
                        ),
                    ],
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: products.isEmpty
                ? const DesktopMessageView(
                    icon: Icons.search_off,
                    title: 'Không có món phù hợp',
                    message: 'Đổi từ khóa hoặc chọn danh mục khác.',
                  )
                : LayoutBuilder(
                    builder: (context, box) {
                      final columns = (box.maxWidth / 190).floor().clamp(2, 5);
                      return Scrollbar(
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
                          children: [
                            for (var i = 0; i < products.length; i += columns)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: IntrinsicHeight(
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      for (var j = 0; j < columns; j++) ...[
                                        if (j > 0) const SizedBox(width: 8),
                                        Expanded(
                                          child: i + j < products.length
                                              ? _ProductTile(
                                                  enabled: widget.enabled,
                                                  product: products[i + j],
                                                  onTap: () =>
                                                      _pick(products[i + j]),
                                                )
                                              : const SizedBox.shrink(),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      );
    },
  );
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({
    required this.product,
    required this.onTap,
    required this.enabled,
  });
  final Product product;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final url = product.imageUrl;
    final hasImage =
        url != null && {'http', 'https'}.contains(Uri.tryParse(url)?.scheme);
    return Material(
      color: AppColors.surfaceContainerLowest,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.outlineVariant),
      ),
      child: InkWell(
        key: Key('pos-product-${product.id}'),
        onTap: product.available && enabled ? onTap : null,
        child: Opacity(
          opacity: product.available ? 1 : .5,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AspectRatio(
                aspectRatio: 1.45,
                child: ColoredBox(
                  color: AppColors.primaryFixed.withValues(alpha: .55),
                  child: hasImage
                      ? Image.network(
                          url,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => _Emoji(product.icon),
                        )
                      : _Emoji(product.icon),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 6, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            product.available
                                ? formatVnd(product.price)
                                : 'Tạm hết',
                            style: TextStyle(
                              fontFamily: 'SpaceGrotesk',
                              fontWeight: FontWeight.w700,
                              color: product.available
                                  ? AppColors.primary
                                  : AppColors.error,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (product.available)
                      Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: enabled
                              ? AppColors.primaryContainer
                              : AppColors.outlineVariant,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.add,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Emoji extends StatelessWidget {
  const _Emoji(this.icon);
  final String icon;

  @override
  Widget build(BuildContext context) =>
      Center(child: Text(icon, style: const TextStyle(fontSize: 38)));
}
