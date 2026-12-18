import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';
import 'customer_scope.dart';

/// Six-tab navigation for Guest and Customer. Labels wrap (never clip) on narrow screens and large text; every cell
/// is at least 48 px tall. Staff's five-tab navigation is a separate widget and is untouched.
class CustomerBottomNavigation extends StatelessWidget {
  const CustomerBottomNavigation({
    required this.selected,
    required this.onSelected,
    this.cartCount = 0,
    this.unreadCount = 0,
    super.key,
  });

  final CustomerTab selected;
  final ValueChanged<CustomerTab> onSelected;
  final int cartCount, unreadCount;

  static const _items = <(CustomerTab, IconData, IconData, String)>[
    (CustomerTab.home, Icons.home_outlined, Icons.home, 'Trang chủ'),
    (CustomerTab.menu, Icons.local_cafe_outlined, Icons.local_cafe, 'Menu'),
    (CustomerTab.scan, Icons.qr_code_scanner, Icons.qr_code_scanner, 'Quét QR'),
    (
      CustomerTab.orders,
      Icons.receipt_long_outlined,
      Icons.receipt_long,
      'Đơn hàng',
    ),
    (
      CustomerTab.notifications,
      Icons.notifications_outlined,
      Icons.notifications,
      'Thông báo',
    ),
    (CustomerTab.profile, Icons.person_outline, Icons.person, 'Tài khoản'),
  ];

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: const Border(top: BorderSide(color: AppColors.outlineVariant)),
    child: SafeArea(
      top: false,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, minHeight: 64),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in _items)
                  Expanded(
                    child: _NavCell(
                      tab: item.$1,
                      icon: item.$2,
                      selectedIcon: item.$3,
                      label: item.$4,
                      selected: item.$1 == selected,
                      badge: switch (item.$1) {
                        CustomerTab.menu => cartCount,
                        CustomerTab.notifications => unreadCount,
                        _ => 0,
                      },
                      onTap: () => onSelected(item.$1),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class _NavCell extends StatelessWidget {
  const _NavCell({
    required this.tab,
    required this.icon,
    required this.selectedIcon,
    required this.label,
    required this.selected,
    required this.badge,
    required this.onTap,
  });
  final CustomerTab tab;
  final IconData icon, selectedIcon;
  final String label;
  final bool selected;
  final int badge;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.primary : AppColors.onSurfaceVariant;
    final isScan = tab == CustomerTab.scan;
    final glyph = Icon(
      selected ? selectedIcon : icon,
      size: isScan ? 24 : 24,
      color: isScan ? AppColors.onPrimary : color,
    );
    Widget iconWidget = isScan
        ? Container(
            width: 44,
            height: 44,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.primary : AppColors.primaryContainer,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: glyph,
          )
        : Container(
            width: 52,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: selected ? AppColors.primaryFixed : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: glyph,
          );
    if (badge > 0) {
      iconWidget = Badge(
        label: Text(badge > 99 ? '99+' : '$badge'),
        child: iconWidget,
      );
    }
    return Semantics(
      button: true,
      selected: selected,
      label: badge > 0 ? '$label, $badge mục' : label,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('customer-tab-${tab.name}'),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 6),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              iconWidget,
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: color,
                  fontSize: 10,
                  height: 1.1,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
