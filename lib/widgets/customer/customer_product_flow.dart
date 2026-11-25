import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../controllers/customer/customer_order_controller.dart';
import '../../models/order_creation_models.dart';
import '../../theme/app_theme.dart';
import '../create_order/product_customization_sheet.dart';
import 'customer_scope.dart';
import 'customer_state_views.dart';

/// Opens the option sheet for [product]. Before a valid QR scan the choice is only remembered (the cart is never
/// written) and the guest is guided to scan; after the scan the same sheet reopens with the same choice.
Future<void> openProductSheet(
  BuildContext context,
  CustomerHub hub,
  Product product, {
  CartItem? initial,
  bool restoringDraft = false,
}) async {
  final scope = CustomerScope.of(context);
  final canOrder = hub.repository.capabilities.cart;
  await showCustomerSheet<void>(
    context,
    builder: (sheetContext) => ProductCustomizationSheet(
      product: product,
      allowedToppings: hub.catalog.allowedToppings(product),
      initialItem: initial,
      restoringDraft: restoringDraft,
      onSave: (item) async {
        Navigator.pop(sheetContext);
        if (!canOrder) {
          // Real-Backend R1 is browse-only: nothing is remembered, no QR prompt, no cart.
          showFeatureUnavailable(context, 'Đặt món bằng QR');
          return;
        }
        if (initial != null && !restoringDraft) {
          final ok = await hub.orders.editItem(initial.id, item);
          if (!context.mounted) return;
          showCustomerMessage(
            context,
            ok
                ? 'Đã cập nhật món trong giỏ.'
                : (hub.orders.cartNotice ?? 'Không cập nhật được món lúc này.'),
            error: !ok,
          );
          return;
        }
        final result = await hub.orders.addItem(item);
        if (!context.mounted) return;
        switch (result) {
          case AddResult.added:
            showCustomerMessage(
              context,
              'Đã thêm ${item.quantity}x ${item.product.name} vào giỏ',
            );
          case AddResult.notScanned:
            hub.orders.rememberSelection(item);
            _askToScan(context, scope);
          case AddResult.locked:
            showCustomerMessage(
              context,
              hub.orders.cartEditable
                  ? 'Bàn đã thanh toán hoặc phiên không nhận thêm món.'
                  : 'Đang xác minh đơn trước, chưa thể thêm món.',
              error: true,
            );
          case AddResult.failed:
            showCustomerMessage(
              context,
              hub.orders.cartNotice ?? 'Chưa thêm được món vào giỏ của bàn.',
              error: true,
            );
        }
      },
    ),
  );
}

void _askToScan(BuildContext context, CustomerScope scope) {
  showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.qr_code_scanner, color: AppColors.primary),
      title: const Text('Quét QR tại bàn để đặt món'),
      content: const Text(
        'Bạn có thể xem và chọn món thoải mái. Để thêm vào giỏ và đặt, hãy quét mã QR trên bàn. '
        'Lựa chọn của bạn được giữ lại và hiện lại sau khi quét.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text('Để sau'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.pop(dialogContext);
            scope.goToTab(CustomerTab.scan);
          },
          child: const Text('Quét QR'),
        ),
      ],
    ),
  );
}
