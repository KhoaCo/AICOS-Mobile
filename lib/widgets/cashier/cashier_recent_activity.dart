import 'package:flutter/material.dart';
import '../../models/cashier_dashboard_data.dart';
import '../../theme/app_theme.dart';
import 'cashier_dashboard_card.dart';

class CashierRecentActivity extends StatelessWidget {
  const CashierRecentActivity({
    required this.activities,
    this.onAll,
    super.key,
  });
  final List<CashierActivity> activities;
  final VoidCallback? onAll;
  @override
  Widget build(BuildContext context) => CashierDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CashierSectionTitle(
          'Hoạt động gần đây',
          action: onAll == null
              ? null
              : TextButton(onPressed: onAll, child: const Text('Xem tất cả')),
        ),
        if (activities.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text('Chưa có hoạt động đã xác minh trong khoảng ngày này.'),
          ),
        for (final item in activities)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  item.financial ? Icons.check_circle : Icons.history,
                  color: item.financial
                      ? AppColors.tertiary
                      : AppColors.primary,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      Text(
                        item.subtitle,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  cashierTime(item.time),
                  style: const TextStyle(fontSize: 11),
                ),
              ],
            ),
          ),
        const Text(
          'Hoạt động vận hành không được cộng thêm vào khoản thu.',
          style: TextStyle(fontSize: 10, color: AppColors.onSurfaceVariant),
        ),
      ],
    ),
  );
}
