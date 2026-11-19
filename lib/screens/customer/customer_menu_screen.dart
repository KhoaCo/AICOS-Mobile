import 'package:flutter/material.dart';

import '../../controllers/customer_cart_controller.dart';
import '../../controllers/customer_session_controller.dart';
import '../../models/customer_models.dart';
import '../../models/customer_order.dart';
import '../../models/order_creation_models.dart';
import '../../navigation/app_router.dart';
import '../../repositories/customer_repository.dart';
import '../../repositories/product_catalog_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/create_order/product_customization_sheet.dart';
import '../../widgets/customer/customer_cart_sheet.dart';
import '../../widgets/customer/customer_common.dart';
import '../../widgets/customer/customer_menu_parts.dart';
import '../../widgets/customer/customer_payment_sheet.dart';
import '../../widgets/customer/customer_product_tile.dart';
import 'payment_receipt_screen.dart';
import 'table_orders_screen.dart';

/// Where the menu is used: at a scanned table, for takeaway (members), or just to look (guests without a table).
enum CustomerMenuMode { table, takeaway, browse }

/// The customer menu: categories, best sellers, drinks with options, the cart and checkout with the (simulated) payment.
class CustomerMenuScreen extends StatefulWidget {
  const CustomerMenuScreen({
    required this.session,
    required this.mode,
    required this.branch,
    this.embedded = false,
    this.onBranchTap,
    super.key,
  });

  final CustomerSessionController session;
  final CustomerMenuMode mode;
  final CustomerBranch branch;

  /// Inside the member tabs (no back button, the shell draws the bottom bar).
  final bool embedded;

  /// Takeaway: lets the member change the pickup branch from the header.
  final VoidCallback? onBranchTap;

  @override
  State<CustomerMenuScreen> createState() => _CustomerMenuScreenState();
}

class _CustomerMenuScreenState extends State<CustomerMenuScreen> {
  final _cart = CustomerCartController();
  late Future<(ProductCatalogData, List<BestSeller>)> _data;
  String? _category;

  CustomerRepository get _repo => widget.session.repository;
  TableSession? get _table => widget.session.table;
  bool get _member => widget.session.isMember;

  @override
  void initState() {
    super.initState();
    _data = _load();
  }

  @override
  void didUpdateWidget(CustomerMenuScreen old) {
    super.didUpdateWidget(old);
    if (old.branch.id != widget.branch.id) {
      _cart.clear();
      setState(() {
        _data = _load();
      });
    }
  }

  @override
  void dispose() {
    _cart.dispose();
    super.dispose();
  }

  Future<(ProductCatalogData, List<BestSeller>)> _load() async => (
    await _repo.menu(widget.branch.id),
    await _repo.bestSellers(widget.branch.id),
  );

  List<Topping> _toppingsFor(Product product, ProductCatalogData data) => data
      .toppings
      .where((t) => product.allowedToppingIds.contains(t.id))
      .toList();

  Future<void> _choose(
    Product product,
    ProductCatalogData data, {
    CartItem? editing,
  }) async {
    if (widget.mode == CustomerMenuMode.browse) {
      _askToOrder();
      return;
    }
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => ProductCustomizationSheet(
        product: product,
        allowedToppings: _toppingsFor(product, data),
        initialItem: editing,
        onSave: (item) {
          editing == null ? _cart.add(item) : _cart.replace(editing.id, item);
          Navigator.pop(sheet);
        },
      ),
    );
  }

  /// Browsing without a table: ordering needs a table QR (dine in) or an account (takeaway).
  void _askToOrder() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Bạn muốn gọi món?',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'Ngồi tại quán: quét mã QR trên bàn để gọi món. Mua mang đi: đăng ký tài khoản để đặt trước, tích điểm và dùng voucher.',
              style: TextStyle(color: AppColors.onSurfaceVariant, height: 1.4),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('browse-register'),
              onPressed: () {
                Navigator.pop(sheet);
                Navigator.pushNamed(context, AppRoutes.customerRegister);
              },
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primaryContainer,
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Đăng ký để đặt mang đi'),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(sheet);
                Navigator.pop(context, 'scan');
              },
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
              ),
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Quét QR tại bàn'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openCart(ProductCatalogData data) async {
    final checkout = await showModalBottomSheet<CustomerCheckout>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CustomerCartSheet(
        cart: _cart,
        repository: _repo,
        branch: widget.branch,
        member: _member,
        atTable: widget.mode == CustomerMenuMode.table,
        onEdit: (item) {
          Navigator.pop(context);
          _choose(item.product, data, editing: item);
        },
      ),
    );
    if (checkout != null && mounted) await _checkout(checkout);
  }

  Future<void> _checkout(CustomerCheckout checkout) async {
    final CustomerOrder order;
    try {
      order = checkout.takeaway
          ? await _repo.placeTakeaway(
              widget.branch,
              checkout.slot!,
              _cart.items,
              voucherCode: _cart.voucherCode,
            )
          : await _repo.placeTableOrder(
              _table!,
              _cart.items,
              voucherCode: _cart.voucherCode,
            );
    } on CustomerException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
      return;
    }
    _cart.clear();
    if (!mounted) return;
    final outcome = await showModalBottomSheet<CustomerPaymentOutcome>(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CustomerPaymentSheet(
        order: order,
        repository: _repo,
        branchId: widget.branch.id,
        allowCallStaff: !checkout.takeaway,
      ),
    );
    if (!mounted) return;
    switch (outcome) {
      case CustomerPaid(:final receipt):
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PaymentReceiptScreen(receipt: receipt),
          ),
        );
      case CustomerCalledStaff(:final cash):
        await _repo.callStaff(_table!, cash: cash);
        if (mounted) {
          showCustomerMessage(
            context,
            'Đã gọi nhân viên. Thu ngân sẽ ra bàn ${_table!.tableCode} thu ${cash ? 'tiền mặt' : 'chuyển khoản'}.',
          );
        }
      case null:
        showCustomerMessage(
          context,
          'Đơn ${order.shortCode} đang chờ thanh toán. Bạn thanh toán lại trong mục đơn hàng nhé.',
        );
    }
  }

  void _openTableOrders() => Navigator.push(
    context,
    MaterialPageRoute<void>(
      builder: (_) =>
          TableOrdersScreen(session: widget.session, table: _table!),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final body = FutureBuilder<(ProductCatalogData, List<BestSeller>)>(
      future: _data,
      builder: (context, snap) {
        if (snap.hasError) {
          return CustomerEmptyState(
            icon: Icons.cloud_off,
            title: 'Không tải được thực đơn',
            action: FilledButton(
              onPressed: () => setState(() {
                _data = _load();
              }),
              child: const Text('Thử lại'),
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final (data, sellers) = snap.data!;
        return _menu(data, sellers);
      },
    );
    return Scaffold(
      appBar: widget.embedded ? null : _appBar(),
      body: SafeArea(top: widget.embedded, bottom: false, child: body),
    );
  }

  PreferredSizeWidget _appBar() => AppBar(
    backgroundColor: AppColors.surface,
    surfaceTintColor: Colors.transparent,
    titleSpacing: 0,
    title: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.mode == CustomerMenuMode.table
              ? 'Bàn ${_table!.tableCode}'
              : 'Thực đơn',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        Text(
          '${_table?.brandName ?? widget.session.brand?.name ?? 'Demo Coffee'} · ${widget.branch.name}',
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
      ],
    ),
    actions: [
      if (widget.mode == CustomerMenuMode.table)
        TextButton.icon(
          key: const Key('table-orders'),
          onPressed: _openTableOrders,
          icon: const Icon(Icons.receipt_long_outlined, size: 20),
          label: const Text('Đã gọi'),
        ),
    ],
  );

  Widget _menu(ProductCatalogData data, List<BestSeller> sellers) {
    final products = data.products;
    final byId = {for (final p in products) p.id: p};
    final categories = {
      for (final p in products) p.categoryName ?? p.category.label,
    }.toList();
    final shown = products
        .where(
          (p) =>
              _category == null ||
              (p.categoryName ?? p.category.label) == _category,
        )
        .toList();
    final best = [for (final s in sellers) ?byId[s.productId]];
    final mine = _member
        ? [
            for (final s in sellers.where((s) => s.orderedByMe > 0))
              ?byId[s.productId],
          ]
        : <Product>[];
    final sold = {for (final s in sellers) s.productId: s};

    return ListenableBuilder(
      listenable: _cart,
      builder: (context, _) => Stack(
        children: [
          ListView(
            padding: EdgeInsets.only(bottom: _cart.isEmpty ? 24 : 96),
            children: [
              if (widget.embedded) _takeawayHeader(),
              if (widget.mode == CustomerMenuMode.table && !_member)
                _guestBanner(),
              if (widget.mode == CustomerMenuMode.browse) _browseBanner(),
              if (mine.isNotEmpty) ...[
                const CustomerSectionTitle('Gợi ý cho bạn'),
                CustomerProductStrip(
                  products: mine,
                  caption: (p) =>
                      'Bạn đã gọi ${sold[p.id]?.orderedByMe ?? 0} lần',
                  onTap: (p) => _choose(p, data),
                ),
              ],
              if (best.isNotEmpty) ...[
                const CustomerSectionTitle('Món bán chạy'),
                CustomerProductStrip(
                  products: best,
                  caption: (p) =>
                      'Đã bán ${sold[p.id]?.soldLast30Days ?? 0} ly/30 ngày',
                  onTap: (p) => _choose(p, data),
                ),
              ],
              const CustomerSectionTitle('Thực đơn'),
              CustomerCategoryChips(
                categories: categories,
                selected: _category,
                onSelected: (c) => setState(() => _category = c),
              ),
              const SizedBox(height: 8),
              for (final p in shown)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: CustomerProductTile(
                    product: p,
                    onTap: () => _choose(p, data),
                  ),
                ),
            ],
          ),
          if (!_cart.isEmpty)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: CustomerCartBar(
                count: _cart.count,
                total: _cart.total,
                onOpen: () => _openCart(data),
              ),
            ),
        ],
      ),
    );
  }

  Widget _takeawayHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    child: Material(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: widget.onBranchTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.surfaceContainerHighest),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.storefront_outlined,
                color: AppColors.primaryContainer,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nhận hàng tại',
                      style: TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      widget.branch.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      widget.branch.address,
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Text(
                'Đổi',
                style: TextStyle(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _banner(IconData icon, String text, {Widget? action}) => Container(
    margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.secondaryFixed,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        Icon(icon, color: AppColors.onSecondaryContainer),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.onSecondaryContainer,
              fontSize: 13,
              height: 1.35,
            ),
          ),
        ),
        ?action,
      ],
    ),
  );

  Widget _guestBanner() => _banner(
    Icons.stars_outlined,
    'Đăng nhập để tích điểm cho đơn này và dùng voucher.',
    action: TextButton(
      onPressed: () => Navigator.pushNamed(context, AppRoutes.login),
      child: const Text('Đăng nhập'),
    ),
  );

  Widget _browseBanner() => _banner(
    Icons.visibility_outlined,
    'Bạn đang xem thực đơn. Quét QR trên bàn để gọi món, hoặc đăng ký để đặt mang đi.',
    action: TextButton(
      key: const Key('browse-banner-register'),
      onPressed: () => Navigator.pushNamed(context, AppRoutes.customerRegister),
      child: const Text('Đăng ký'),
    ),
  );
}
