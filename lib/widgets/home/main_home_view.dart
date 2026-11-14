import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import 'quick_actions_section.dart';

class MainHomeView extends StatelessWidget {
  const MainHomeView({
    required this.areas,
    required this.sessions,
    required this.onTables,
    required this.onOrders,
    required this.onTable,
    required this.canOperateCounter,
    this.onCashierShift,
    super.key,
  });
  final List<MainTableArea> areas;
  final List<MainTableSession> sessions;
  final VoidCallback onTables, onOrders;
  final ValueChanged<MainDiningTable> onTable;
  final bool canOperateCounter;
  final VoidCallback? onCashierShift;
  @override
  Widget build(BuildContext context) {
    final requested = sessions.where((s) => s.billRequested).toList();
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (canOperateCounter && onCashierShift != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.point_of_sale),
              title: const Text('Ca thu ngân'),
              subtitle: const Text('Mở ca, kiểm đếm tiền và đối soát'),
              onTap: onCashierShift,
            ),
          ),
        QuickActionsSection(
          canManagePayments: canOperateCounter,
          showTableOperations: false,
          onAction: (action) => action == 'Tạo đơn mới' || action == 'Sơ đồ bàn'
              ? onTables()
              : onOrders(),
        ),
        const SizedBox(height: 16),
        Card(
          child: ListTile(
            leading: const Icon(Icons.table_restaurant_outlined),
            title: Text(
              '${areas.fold<int>(0, (sum, a) => sum + a.tables.length)} bàn · ${sessions.length} phiên đang mở',
            ),
            subtitle: const Text('Sơ đồ bàn và các phiên phục vụ'),
            onTap: onTables,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            const Expanded(
              child: Text(
                'Cần xử lý ngay',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
            TextButton(onPressed: onTables, child: const Text('Xem tất cả')),
          ],
        ),
        if (requested.isEmpty)
          const Text('Chưa có yêu cầu tính bill từ phiên bàn.'),
        for (final session in requested.take(5))
          Card(
            child: ListTile(
              leading: const Icon(Icons.receipt_long_outlined),
              title: Text('Bàn ${session.tableCode} yêu cầu tính bill'),
              subtitle: const Text('Chưa đồng nghĩa đã nhận tiền'),
              onTap: () {
                final table = areas
                    .expand((a) => a.tables)
                    .where((t) => t.id == session.tableId)
                    .firstOrNull;
                if (table != null) onTable(table);
              },
            ),
          ),
        if (requested.length > 5)
          Text('Còn ${requested.length - 5} yêu cầu. Xem trong Sơ đồ bàn.'),
        const SizedBox(height: 12),
        const Text(
          'Thông tin ca làm việc và các yêu cầu hỗ trợ chưa được đồng bộ. '
          'Không dùng số liệu demo trong phiên thật.',
        ),
      ],
    );
  }
}
