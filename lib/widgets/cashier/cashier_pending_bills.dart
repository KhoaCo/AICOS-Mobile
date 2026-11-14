import 'package:flutter/material.dart';
import '../../models/cashier_dashboard_data.dart';
import '../../utils/display_formatters.dart';
import '../../theme/app_theme.dart';
import 'cashier_dashboard_card.dart';

class CashierPendingBills extends StatelessWidget {
  const CashierPendingBills({
    required this.bills,
    required this.onBill,
    required this.onMore,
    required this.checkedSessions,
    this.error,
    this.onAll,
    this.loading = false,
    super.key,
  });
  final List<CashierPendingBill> bills;
  final ValueChanged<CashierPendingBill> onBill;
  final VoidCallback? onMore, onAll;
  final int checkedSessions;
  final String? error;
  final bool loading;
  @override
  Widget build(BuildContext context) => CashierDashboardCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CashierSectionTitle(
          'Hóa đơn cần xử lý',
          action: onAll == null
              ? null
              : TextButton(onPressed: onAll, child: const Text('Xem tất cả')),
        ),
        Text(
          '${bills.length} Bill chờ đã tải · $checkedSessions phiên đã kiểm tra',
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 10),
        if (error != null)
          Text(error!, style: const TextStyle(color: AppColors.error)),
        if (!loading && bills.isEmpty && error == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 18),
            child: Text('Chưa có Bill cần xử lý trong các phiên đã tải.'),
          ),
        for (final entry in bills)
          InkWell(
            onTap: () => onBill(entry),
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.primaryFixed.withValues(alpha: .3),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.table_restaurant_outlined,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          entry.location,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${entry.quantity} món · ${formatVnd(entry.bill.total)}',
                        ),
                        Text(
                          'Phiên mở ${cashierTime(entry.openedAt)} · ${entry.status}',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.secondary,
                          ),
                        ),
                        Text(
                          'Bill ${entry.bill.id}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
            ),
          ),
        if (loading) const LinearProgressIndicator(),
        if (onMore != null)
          TextButton(
            onPressed: loading ? null : onMore,
            child: const Text('Tải thêm phiên bàn'),
          ),
        if (error != null)
          const Text(
            'Số Bill trên chưa phải tổng toàn chi nhánh.',
            style: TextStyle(fontSize: 11),
          ),
      ],
    ),
  );
}
