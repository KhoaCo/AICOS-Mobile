import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../screens/customer/customer_order_success_screen.dart';
import 'customer_cart_panel.dart';
import 'customer_scope.dart';
import 'customer_state_views.dart';

/// Floating summary above the navigation when the cart has lines. Hidden on wide screens, where the cart is a pane.
class CustomerCartBar extends StatelessWidget {
  const CustomerCartBar({required this.hub, super.key});
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: hub.orders,
    builder: (context, _) {
      final orders = hub.orders;
      if (orders.cart.isEmpty || MediaQuery.sizeOf(context).width >= 840) {
        return const SizedBox.shrink();
      }
      return Material(
        color: AppColors.surface,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: FilledButton(
                key: const ValueKey('cart-bar'),
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                ),
                onPressed: () => showCartSheet(context, hub),
                child: Row(
                  children: [
                    Badge(
                      label: Text('${orders.cartCount}'),
                      child: const Icon(Icons.shopping_bag_outlined),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'Xem giỏ hàng',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    Text(
                      formatVnd(orders.cartTotal),
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}

Future<void> showCartSheet(BuildContext context, CustomerHub hub) {
  final scope = CustomerScope.of(context);
  final navigator = Navigator.of(context);
  return showCustomerSheet<void>(
    context,
    builder: (sheetContext) => SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          12,
          12,
          12,
          12 + MediaQuery.viewInsetsOf(sheetContext).bottom,
        ),
        child: CustomerCartPanel(
          hub: hub,
          onSubmitted: () {
            Navigator.of(sheetContext).pop();
            openOrderSuccess(navigator, hub, scope);
          },
        ),
      ),
    ),
  );
}
