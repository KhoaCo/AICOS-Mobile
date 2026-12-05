import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_style.dart';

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
            child: _NavItem(
              key: Key('cashier-tab-${section.name}'),
              icon: section.icon,
              label: section.label,
              badge: switch (section) {
                CashierSection.order => controller.order.menu.totalQuantity,
                CashierSection.notifications => controller.unreadNotifications,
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

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.badge = 0,
    super.key,
  });
  final IconData icon;
  final String label;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? DesktopColors.sidebarSelected : Colors.transparent,
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        child: Row(
          children: [
            Icon(icon, size: 20, color: DesktopColors.sidebarText),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                  color: DesktopColors.sidebarText,
                ),
              ),
            ),
            if (badge > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: selected
                      ? DesktopColors.sidebar
                      : DesktopColors.sidebarSelected,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '$badge',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: DesktopColors.sidebarText,
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
