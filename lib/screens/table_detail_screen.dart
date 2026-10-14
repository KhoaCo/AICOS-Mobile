import 'package:flutter/material.dart';

import '../models/demo_table_repository.dart';
import '../models/table_model.dart';
import '../theme/app_theme.dart';
import 'create_order_screen.dart';
import '../widgets/table_detail/bar_status_notices.dart';
import '../widgets/table_detail/order_round_card.dart';
import '../widgets/table_detail/table_detail_action_bar.dart';
import '../widgets/table_detail/table_information_card.dart';
import '../widgets/table_detail/table_total_card.dart';

class TableDetailScreen extends StatelessWidget {
  const TableDetailScreen({required this.tableCode, super.key});

  final String tableCode;

  @override
  Widget build(BuildContext context) {
    final table = DemoTableRepository.instance.findByCode(tableCode);
    if (table == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết bàn')),
        body: const Center(child: Text('Không tìm thấy dữ liệu bàn.')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          tooltip: 'Quay lại',
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.arrow_back),
        ),
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chi tiết bàn ${table.code}',
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            const Text(
              'AICOS Coffee · Chi nhánh Q.1',
              style: TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
        ),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: CircleAvatar(
              radius: 17,
              backgroundColor: AppColors.primaryFixed,
              child: Icon(Icons.person, color: AppColors.primary, size: 20),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TableInformationCard(table: table),
            const SizedBox(height: 10),
            BarStatusNotices(orders: table.orders),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Các lượt gọi món',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                ),
                _OrderCount(table: table),
              ],
            ),
            const SizedBox(height: 9),
            for (var index = 0; index < table.orders.length; index++) ...[
              if (index > 0) const SizedBox(height: 10),
              OrderRoundCard(index: index, order: table.orders[index]),
            ],
            const SizedBox(height: 14),
            TableTotalCard(table: table),
          ],
        ),
      ),
      bottomNavigationBar: TableDetailActionBar(
        onViewBill: () => _showMessage(
          context,
          'Đang mở danh sách bill chỉ đọc của bàn ${table.code}.',
        ),
        onMoveTable: () => _showMessage(
          context,
          'Chức năng đổi bàn đang chờ màn hình nghiệp vụ.',
        ),
        onAddItems: () => Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => CreateOrderScreen(tableCode: table.code),
          ),
        ),
      ),
    );
  }

  static void _showMessage(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _OrderCount extends StatelessWidget {
  const _OrderCount({required this.table});

  final TableModel table;

  @override
  Widget build(BuildContext context) {
    final itemCount = table.orders.fold<int>(
      0,
      (sum, order) => sum + order.itemCount,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${table.orders.length} lượt · $itemCount món',
        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
      ),
    );
  }
}
