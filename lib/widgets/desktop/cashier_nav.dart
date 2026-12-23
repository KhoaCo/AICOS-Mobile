import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_style.dart';
import 'sidebar_nav_item.dart';

/// The Cashier sections as sidebar items (wide and medium windows). The items keep the keys the tabs had, so a narrow window, which
/// shows the same sections as chips, and a wide one behave the same way.
class CashierSectionNav extends StatelessWidget {
  const CashierSectionNav({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in CashierSection.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: SidebarNavItem(
              key: Key('cashier-tab-${section.name}'),
              icon: section.icon,
              label: section.label,
              badge: switch (section) {
                CashierSection.order => controller.order.menu.totalQuantity,
                CashierSection.notifications => controller.unreadNotifications,
                CashierSection.payslips => controller.payslips.toConfirm,
                _ => 0,
              },
              selected: controller.section == section,
              onTap: () => controller.showSection(section),
            ),
          ),
      ],
    ),
  );
}
