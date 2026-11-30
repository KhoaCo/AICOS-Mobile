import 'package:flutter/material.dart';

import '../../../controllers/customer/customer_context_controller.dart';
import '../../../controllers/customer/customer_hub.dart';
import '../../../models/customer/customer_models.dart';
import '../../../models/order_creation_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/display_formatters.dart';
import '../../../widgets/create_order/product_customization_sheet.dart';
import '../../../widgets/customer/customer_login_sheet.dart';
import '../../../widgets/customer/customer_product_card.dart';
import '../../../widgets/customer/customer_state_views.dart';
import 'pickup_checkout_screen.dart';

/// Entry of the pre-order ("Đặt trước đến lấy"). It is a separate mode from ordering at the table: its own branch, menu and cart.
/// A table cart or order that already exists stays exactly as it is.
Future<void> openPickupFlow(BuildContext context, CustomerHub hub) async {
  final pickup = hub.pickup;
  if (pickup == null) {
    await showFeatureUnavailable(context, 'Đặt trước đến lấy');
    return;
  }
  if (hub.orders.hasActivity) {
    final go = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.swap_horiz, color: AppColors.primary),
        title: const Text('Chuyển sang đặt trước?'),
        content: const Text(
          'Bạn đang có giỏ hoặc đơn ở bàn. Đặt trước là một đơn riêng để đến chi nhánh nhận món; '
          'giỏ và đơn ở bàn được giữ nguyên, không bị trộn vào.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ở lại bàn'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Tiếp tục đặt trước'),
          ),
        ],
      ),
    );
    if (go != true || !context.mounted) return;
  }
  // The draft the customer already had (for example before signing in) is shown as it was left.
  if (pickup.branch != null && pickup.hasDraft) {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => PickupMenuScreen(hub: hub)));
    return;
  }
  await Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => PickupBranchScreen(hub: hub)));
}

/// Step 1: which branch will you collect from.
class PickupBranchScreen extends StatelessWidget {
  const PickupBranchScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) {
    final pickup = hub.pickup!;
    return ListenableBuilder(
      listenable: Listenable.merge([pickup, hub.context]),
      builder: (context, _) {
        final branches = pickup.branches;
        final status = hub.context.status;
        return Scaffold(
          appBar: AppBar(title: const Text('Đặt trước đến lấy')),
          body: SafeArea(
            child: CustomerContentBox(
              maxWidth: 640,
              child: Builder(
                builder: (context) {
                  if (status == LoadStatus.loading && branches.isEmpty) {
                    return const CustomerLoadingView(
                      label: 'Đang tải chi nhánh…',
                    );
                  }
                  if (branches.isEmpty) {
                    return CustomerErrorView(
                      message:
                          hub.context.error ??
                          'Chưa có chi nhánh để đặt trước.',
                      onRetry: hub.reload,
                    );
                  }
                  return ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      const Text(
                        'Chọn chi nhánh bạn sẽ đến lấy món',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Bạn không cần quét QR bàn. Chọn món, chọn giờ, rồi đến chi nhánh đưa mã đơn để nhận.',
                        style: TextStyle(
                          color: AppColors.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      if (hub.isDemo) ...[
                        const SizedBox(height: 8),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: DemoBadge(label: 'DEMO · không thu tiền thật'),
                        ),
                      ],
                      const SizedBox(height: 14),
                      for (final branch in branches)
                        _BranchCard(
                          branch: branch,
                          selected: pickup.branch?.id == branch.id,
                          onTap: () => _choose(context, branch),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _choose(BuildContext context, CustomerBranch branch) async {
    final pickup = hub.pickup!;
    var confirmed = false;
    if (pickup.branchChangeNeedsConfirm(branch)) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Đổi chi nhánh?'),
          content: Text(
            'Giỏ đặt trước đang có ${pickup.cartCount} món của ${pickup.branch?.name}. '
            'Menu mỗi chi nhánh khác nhau nên giỏ sẽ được xóa nếu bạn đổi sang ${branch.name}.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Giữ giỏ'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Đổi và xóa giỏ'),
            ),
          ],
        ),
      );
      if (ok != true) return;
      confirmed = true;
    }
    await pickup.chooseBranch(branch, confirmed: confirmed);
    if (!context.mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => PickupMenuScreen(hub: hub)));
  }
}

class _BranchCard extends StatelessWidget {
  const _BranchCard({
    required this.branch,
    required this.selected,
    required this.onTap,
  });
  final CustomerBranch branch;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        key: ValueKey('pickup-branch-${branch.id}'),
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? AppColors.primary
                  : AppColors.surfaceContainerHighest,
              width: selected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.storefront_outlined, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      branch.name,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      branch.address ?? 'Chưa cập nhật địa chỉ',
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 13,
                      ),
                    ),
                    if (branch.hours != null)
                      Text(
                        'Giờ mở cửa: ${branch.hours}',
                        style: const TextStyle(
                          color: AppColors.outline,
                          fontSize: 12,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Step 2: the menu of the chosen branch, with its own cart. Browsing needs no sign-in.
class PickupMenuScreen extends StatefulWidget {
  const PickupMenuScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  State<PickupMenuScreen> createState() => _PickupMenuScreenState();
}

class _PickupMenuScreenState extends State<PickupMenuScreen> {
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.hub.pickup!.loadMenu();
    });
  }

  Future<void> _open(Product product, {CartItem? initial}) async {
    final pickup = widget.hub.pickup!;
    await showCustomerSheet<void>(
      context,
      builder: (sheetContext) => ProductCustomizationSheet(
        product: product,
        allowedToppings: pickup.allowedToppings(product),
        initialItem: initial,
        onSave: (item) {
          Navigator.pop(sheetContext);
          final ok = initial == null
              ? pickup.addItem(item)
              : pickup.replaceItem(initial.id, item);
          if (!mounted) return;
          showCustomerMessage(
            context,
            ok
                ? 'Đã thêm ${item.quantity}x ${item.product.name} vào giỏ đặt trước'
                : 'Đang xác minh đơn trước, chưa sửa được giỏ.',
            error: !ok,
          );
        },
      ),
    );
  }

  Future<void> _next() async {
    final pickup = widget.hub.pickup!;
    if (!pickup.signedIn) {
      final ok = await showCustomerLogin(context, widget.hub);
      if (!ok || !mounted) return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PickupCheckoutScreen(hub: widget.hub),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pickup = widget.hub.pickup!;
    return ListenableBuilder(
      listenable: pickup,
      builder: (context, _) {
        final needle = _query.trim().toLowerCase();
        final products = [
          for (final p in pickup.products)
            if (needle.isEmpty || p.name.toLowerCase().contains(needle)) p,
        ];
        return Scaffold(
          appBar: AppBar(
            title: Text(pickup.branch?.name ?? 'Menu đặt trước'),
            actions: [
              TextButton(
                key: const ValueKey('pickup-change-branch'),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Đổi chi nhánh'),
              ),
            ],
          ),
          body: SafeArea(
            child: CustomerContentBox(
              maxWidth: 640,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: TextField(
                      key: const ValueKey('pickup-search'),
                      onChanged: (v) => setState(() => _query = v),
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search),
                        hintText: 'Tìm món',
                        isDense: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: switch (pickup.menuStatus) {
                      LoadStatus.loading || LoadStatus.idle =>
                        const CustomerLoadingView(label: 'Đang tải menu…'),
                      LoadStatus.error => CustomerErrorView(
                        message: pickup.menuError ?? 'Không tải được menu.',
                        onRetry: pickup.loadMenu,
                      ),
                      LoadStatus.ready when products.isEmpty =>
                        const CustomerEmptyView(
                          icon: Icons.search_off,
                          title: 'Không có món phù hợp',
                          message: 'Thử từ khóa khác.',
                        ),
                      LoadStatus.ready => ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        itemCount: products.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, i) => CustomerProductCard(
                          product: products[i],
                          onOpen: () => _open(products[i]),
                        ),
                      ),
                    },
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: pickup.cartCount == 0
              ? null
              : SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    child: FilledButton.icon(
                      key: const ValueKey('pickup-to-checkout'),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                      ),
                      onPressed: _next,
                      icon: const Icon(Icons.shopping_bag_outlined),
                      label: Text(
                        'Giỏ đặt trước · ${pickup.cartCount} món · ${formatVnd(pickup.cartTotal)}',
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}
