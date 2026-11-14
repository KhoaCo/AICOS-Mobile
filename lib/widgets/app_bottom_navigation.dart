import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

class AppBottomNavigation extends StatelessWidget {
  const AppBottomNavigation({
    required this.selectedIndex,
    required this.onSelected,
    this.notificationCount = 0,
    this.cashierMode = false,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;
  final int notificationCount;
  final bool cashierMode;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      selectedIndex: selectedIndex,
      onDestinationSelected: onSelected,
      height: 68,
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.primaryFixed,
      labelTextStyle: WidgetStateProperty.resolveWith(
        (states) => TextStyle(
          color: states.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.onSurfaceVariant,
          fontSize: 10,
          fontWeight: states.contains(WidgetState.selected)
              ? FontWeight.w700
              : FontWeight.w500,
        ),
      ),
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard),
          label: 'Trang chủ',
        ),
        const NavigationDestination(
          icon: Icon(Icons.table_restaurant_outlined),
          selectedIcon: Icon(Icons.table_restaurant),
          label: 'Bàn',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          label: cashierMode ? 'Hóa đơn' : 'Đơn hàng',
        ),
        if (cashierMode)
          const NavigationDestination(
            icon: Icon(Icons.point_of_sale),
            label: 'Ca thu ngân',
          )
        else
          NavigationDestination(
            icon: Badge(
              isLabelVisible: notificationCount > 0,
              label: Text('$notificationCount'),
              child: const Icon(Icons.notifications_outlined),
            ),
            selectedIcon: Badge(
              isLabelVisible: notificationCount > 0,
              label: Text('$notificationCount'),
              child: const Icon(Icons.notifications),
            ),
            label: 'Thông báo',
          ),
        const NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person),
          label: 'Cá nhân',
        ),
      ],
    );
  }
}
