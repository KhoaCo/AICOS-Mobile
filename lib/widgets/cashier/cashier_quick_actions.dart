import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';
import 'cashier_dashboard_card.dart';

class CashierQuickActions extends StatelessWidget {
  const CashierQuickActions({
    required this.onTables,
    required this.onTakeaway,
    required this.onShift,
    required this.onHistory,
    required this.transferEnabled,
    super.key,
  });
  final VoidCallback onTables, onTakeaway, onShift, onHistory;
  final bool transferEnabled;
  @override
  Widget build(BuildContext context) => CashierDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CashierSectionTitle('Thao tác nhanh'),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, box) {
            final width = box.hasBoundedWidth
                ? box.maxWidth
                : MediaQuery.sizeOf(context).width;
            if (!width.isFinite || width <= 0) {
              return const SizedBox.shrink();
            }
            final scale = MediaQuery.textScalerOf(context).scale(12) / 12;
            final columns = ((width + 10) / (110 * scale + 10)).floor().clamp(
              1,
              3,
            );
            final actions = <(String, IconData, VoidCallback?, String?)>[
              ('Thanh toán bàn', Icons.qr_code, onTables, null),
              ('Đơn mang về', Icons.takeout_dining_outlined, onTakeaway, null),
              (
                'Tách Bill',
                Icons.call_split,
                null,
                'Phân bổ xem từ Bill; thanh toán nhóm chưa được mở.',
              ),
              (
                'Chuyển bàn',
                Icons.table_restaurant_outlined,
                transferEnabled ? onTables : null,
                transferEnabled
                    ? null
                    : 'Hệ thống chưa xác nhận bật chuyển bàn bền vững.',
              ),
              ('Lịch sử giao dịch', Icons.history, onHistory, null),
              ('Ca thu ngân', Icons.point_of_sale, onShift, null),
            ];
            return Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final a in actions)
                  SizedBox(
                    width: (width - (columns - 1) * 10) / columns,
                    child: Tooltip(
                      message: a.$4 ?? a.$1,
                      child: OutlinedButton(
                        onPressed: a.$3,
                        style: OutlinedButton.styleFrom(
                          backgroundColor: AppColors.primaryFixed.withValues(
                            alpha: .22,
                          ),
                          side: BorderSide(
                            color: AppColors.outlineVariant.withValues(
                              alpha: .3,
                            ),
                          ),
                          padding: const EdgeInsets.symmetric(
                            vertical: 16,
                            horizontal: 6,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                        ),
                        child: Column(
                          children: [
                            Icon(a.$2, size: 26),
                            const SizedBox(height: 8),
                            Text(
                              a.$1,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12),
                            ),
                            if (a.$3 == null)
                              const Text(
                                'Chưa khả dụng',
                                style: TextStyle(fontSize: 9),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}
