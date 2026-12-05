import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import 'desktop_state_views.dart';
import 'order_cart_panel.dart';
import 'pos_menu_panel.dart';
import 'sales_bar.dart';
import 'sales_mode_tiles.dart';

/// The sales page: the table (or a takeaway order) and the state of its session on top, the menu on the left, the order on the right. A
/// narrow window shows the menu or the order, one at a time (the choice is kept by the order controller). The menu is locked while an
/// order has no answer.
class CashierOrderView extends StatelessWidget {
  const CashierOrderView({required this.controller, this.trailing, super.key});
  final DesktopCashierController controller;

  /// The shift, refresh and notification controls, shown in the page header when it replaces the greeting line.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final order = controller.order;
    final cart = OrderCartPanel(
      controller: order,
      cashier: controller,
      onPickTable: () => controller.showSection(CashierSection.tables),
      onStartTakeaway: controller.startTakeawayOrder,
      onCheckTable: () {
        final t = order.table;
        if (order.takeaway) {
          controller.showSection(CashierSection.takeaway);
          return;
        }
        controller.showSection(CashierSection.tables);
        if (t != null) controller.selectTable(t.id);
      },
    );
    final menu = ListenableBuilder(
      listenable: order,
      builder: (context, _) => PosMenuPanel(
        menu: order.menu,
        enabled: (order.table != null || order.takeaway) && !order.locked,
      ),
    );
    final size = DesktopSize.of(context);
    Widget bar(bool compact) => ListenableBuilder(
      listenable: Listenable.merge([controller, order]),
      builder: (context, _) =>
          SalesTableBar(controller: controller, compact: compact),
    );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    Widget bodyFor(bool tight) => switch (size) {
      DesktopSize.compact => ListenableBuilder(
        listenable: Listenable.merge([order, order.menu]),
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                ChoiceChip(
                  key: const Key('order-tab-menu'),
                  selected: !order.showCart,
                  onSelected: (_) => order.setShowCart(false),
                  label: const Text('Menu'),
                ),
                ChoiceChip(
                  key: const Key('order-tab-cart'),
                  selected: order.showCart,
                  onSelected: (_) => order.setShowCart(true),
                  label: Text(
                    order.menu.cart.isEmpty
                        ? 'Giỏ'
                        : 'Giỏ (${order.menu.totalQuantity})',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(child: DesktopPanel(child: order.showCart ? cart : menu)),
          ],
        ),
      ),
      _ => Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // The ways to start sit above the menu (a short window leaves them to the link in the table bar).
                if (!tight) ...[
                  ListenableBuilder(
                    listenable: Listenable.merge([controller, order]),
                    builder: (context, _) =>
                        SalesModeTiles(controller: controller),
                  ),
                  const SizedBox(height: 10),
                ],
                Expanded(child: DesktopPanel(child: menu)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: size == DesktopSize.wide ? 440 : 380,
            child: DesktopPanel(child: cart),
          ),
        ],
      ),
    };
    return LayoutBuilder(
      builder: (context, space) {
        // Short for its text size: the title goes and the table bar shrinks, so the order and its send button keep the room.
        final tight = space.maxHeight < 600 * (scale < 1 ? 1.0 : scale);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (size != DesktopSize.compact && (!tight || trailing != null))
              SalesHeader(
                wide: size == DesktopSize.wide,
                trailing: trailing,
                tight: tight,
              ),
            if (size != DesktopSize.compact) bar(tight),
            Expanded(
              child: Padding(
                padding: size == DesktopSize.compact
                    ? const EdgeInsets.all(12)
                    : const EdgeInsets.fromLTRB(16, 0, 16, 16),
                // With very little height the panels keep a workable height and the area scrolls, rather than squeezing the menu and
                // the order until their buttons no longer fit.
                child: LayoutBuilder(
                  builder: (context, box) => box.maxHeight >= 260
                      ? bodyFor(tight)
                      : SingleChildScrollView(
                          child: SizedBox(height: 260, child: bodyFor(tight)),
                        ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
