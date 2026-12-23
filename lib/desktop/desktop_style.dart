import 'package:flutter/material.dart';

import 'desktop_cashier_controller.dart';

/// Colours of the desktop frame (the dark sidebar and its items), taken from the cashier design mock-up. The content area keeps the
/// app's own light surfaces.
abstract final class DesktopColors {
  static const sidebar = Color(0xFF4A2F1F);
  static const sidebarSelected = Color(0xFFB8805A);
  static const sidebarText = Color(0xFFF6EBDF);
  static const sidebarMuted = Color(0xFFCDB8A8);
  static const sidebarDivider = Color(0x33FFFFFF);
}

/// What each Cashier section looks like in the sidebar.
extension CashierSectionStyle on CashierSection {
  IconData get icon => switch (this) {
    CashierSection.home => Icons.home_outlined,
    CashierSection.tables => Icons.grid_view_outlined,
    CashierSection.order => Icons.shopping_cart_outlined,
    CashierSection.takeaway => Icons.shopping_bag_outlined,
    CashierSection.orders => Icons.receipt_long_outlined,
    CashierSection.shifts => Icons.work_history_outlined,
    CashierSection.schedule => Icons.event_available_outlined,
    CashierSection.payslips => Icons.payments_outlined,
    CashierSection.reports => Icons.bar_chart_outlined,
    CashierSection.transactions => Icons.swap_horiz,
    CashierSection.notifications => Icons.notifications_none,
    CashierSection.settings => Icons.settings_outlined,
  };
}
