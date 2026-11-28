import 'package:flutter/material.dart';

import '../../controllers/customer/customer_catalog_controller.dart';
import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/customer_cart_panel.dart';
import 'customer_order_success_screen.dart';
import '../../widgets/customer/customer_grid.dart';
import '../../widgets/customer/customer_product_card.dart';
import '../../widgets/customer/customer_product_flow.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/customer_tab_header.dart';

/// Menu: public search + category filter + product grid. Browsing and customising never write the cart before a QR scan.
class CustomerMenuTab extends StatefulWidget {
  const CustomerMenuTab({super.key});

  @override
  State<CustomerMenuTab> createState() => _CustomerMenuTabState();
}

class _CustomerMenuTabState extends State<CustomerMenuTab> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hub = CustomerScope.of(context).hub;
    return ListenableBuilder(
      listenable: Listenable.merge([hub.catalog, hub.context, hub.orders]),
      builder: (context, _) => LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 840;
          final catalog = _Catalog(hub: hub, search: _search);
          return CustomerContentBox(
            maxWidth: wide ? 1400 : 1100,
            child: wide
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 3, child: catalog),
                      SizedBox(
                        width: 340,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(0, 12, 16, 12),
                          child: SingleChildScrollView(
                            child: CustomerCartPanel(
                              hub: hub,
                              onSubmitted: () => openOrderSuccess(
                                Navigator.of(context),
                                hub,
                                CustomerScope.of(context),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : catalog,
          );
        },
      ),
    );
  }
}

class _Catalog extends StatelessWidget {
  const _Catalog({required this.hub, required this.search});
  final CustomerHub hub;
  final TextEditingController search;

  @override
  Widget build(BuildContext context) {
    final catalog = hub.catalog;
    final session = hub.context.session;
    // One scrolling page: on short screens or with large text the search and chips scroll away instead of
    // squeezing the product list to nothing.
    return ListView(
      key: const PageStorageKey('customer-menu'),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        CustomerTabHeader(
          title: 'Menu',
          showDemo: hub.isDemo,
          subtitle: !hub.repository.capabilities.scan
              ? 'Thực đơn của ${hub.context.branch?.name ?? 'chi nhánh'}'
              : session == null
              ? 'Chưa quét QR · xem và chọn món, quét để đặt'
              : [
                  'Bàn ${session.tableCode}',
                  session.placeLabel,
                  ?hub.context.branch?.name,
                ].where((part) => part.isNotEmpty).join(' · '),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: TextField(
            key: const ValueKey('menu-search'),
            controller: search,
            onChanged: catalog.setQuery,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Tìm món (không cần dấu)…',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: catalog.query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xóa tìm kiếm',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        search.clear();
                        catalog.setQuery('');
                      },
                    ),
              isDense: true,
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.outlineVariant),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              for (final category in [
                const CatalogCategory(
                  CustomerCatalogController.allKey,
                  'Tất cả',
                ),
                ...catalog.categories,
              ])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    key: ValueKey('category-${category.key}'),
                    label: Text(category.label),
                    selected: catalog.selectedCategory == category.key,
                    onSelected: (_) => catalog.selectCategory(category.key),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        _body(context),
      ],
    );
  }

  Widget _body(BuildContext context) {
    final catalog = hub.catalog;
    final ctx = hub.context;
    if (!hub.isDemo && ctx.branch == null) {
      // The real menu needs a branch first: show why there is none instead of a spinner that never ends.
      return SizedBox(
        height: 320,
        child: ctx.status == LoadStatus.error
            ? CustomerErrorView(
                message: ctx.error ?? 'Không tải được danh sách chi nhánh.',
                onRetry: hub.reload,
              )
            : const CustomerLoadingView(label: 'Đang tải chi nhánh…'),
      );
    }
    if (catalog.status == LoadStatus.error) {
      return SizedBox(
        height: 320,
        child: CustomerErrorView(
          message: catalog.error ?? 'Không tải được thực đơn.',
          onRetry: catalog.load,
        ),
      );
    }
    if (catalog.status != LoadStatus.ready) {
      return const SizedBox(
        height: 240,
        child: CustomerLoadingView(label: 'Đang tải thực đơn…'),
      );
    }
    final products = catalog.filtered;
    if (products.isEmpty) {
      return SizedBox(
        height: 320,
        child: CustomerEmptyView(
          icon: Icons.search_off,
          title: 'Không tìm thấy món',
          message: 'Thử từ khóa khác hoặc xem tất cả danh mục.',
          actionLabel: 'Xóa bộ lọc',
          onAction: () {
            search.clear();
            catalog.setQuery('');
            catalog.selectCategory(CustomerCatalogController.allKey);
          },
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: CustomerGrid(
        minTileWidth: 300,
        children: [
          for (final product in products)
            CustomerProductCard(
              product: product,
              onOpen: () => openProductSheet(context, hub, product),
            ),
        ],
      ),
    );
  }
}
