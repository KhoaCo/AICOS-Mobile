import 'package:flutter/material.dart';

import '../models/main_operations.dart';
import '../models/authentication_models.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/main_table_detail_repository.dart';
import '../widgets/table_detail/table_total_card.dart';
import '../widgets/billing/main_session_close_button.dart';
import '../widgets/table_detail/table_detail_app_bar.dart';
import '../widgets/table_detail/main_table_action_handler.dart';
import '../widgets/table_detail/order_detail_sheet.dart';
import '../theme/app_theme.dart';
import 'create_order_screen.dart';
import 'main_order_detail_screen.dart';
import 'table_detail_screen.dart';

/// Only coordinates the main adapter with the existing Table Detail UI.
class MainTableDetailScreen extends StatefulWidget {
  const MainTableDetailScreen({
    required this.table,
    required this.repository,
    this.branchName,
    super.key,
  });
  final MainDiningTable table;
  final MainOperationsRepository repository;
  final String? branchName;
  @override
  State<MainTableDetailScreen> createState() => _MainTableDetailState();
}

class _MainTableDetailState extends State<MainTableDetailScreen> {
  late final _details = MainTableDetailRepository(
    widget.repository,
    widget.table,
  );
  late final _actions = MainTableActionHandler(widget.repository, _details);
  @override
  Widget build(BuildContext context) => TableDetailScreen(
    tableCode: widget.table.code,
    branchLabel: widget.branchName == null
        ? 'AICOS Coffee'
        : 'AICOS Coffee · ${widget.branchName}',
    statusLabel: !_details.diningTable.canOrder
        ? _details.diningTable.statusLabel
        : null,
    billActionLabel: widget.repository.identity.user?.canOperateCounter == true
        ? 'Bill & thanh toán'
        : 'Yêu cầu thanh toán',
    repository: _details,
    availableTableActions: {
      TableDetailMenuAction.moveTable,
      if (_details.due == 0 && _details.loadError == null)
        TableDetailMenuAction.endSession,
    },
    onTableAction: (_, action) => _actions.run(context, action, () {
      if (mounted) Navigator.pop(context);
    }),
    allowAddItems: widget.repository.identity.user?.canOperateCounter == true,
    onAddItems: () async {
      await _details.refresh();
      if (!context.mounted) return;
      if (_details.loadError != null || !_details.diningTable.canOrder) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bàn chưa sẵn sàng nhận đơn. Vui lòng tải lại.'),
          ),
        );
        return;
      }
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => CreateOrderScreen.main(
            repository: widget.repository,
            branchId: widget.table.branchId,
            table: _details.diningTable,
            expectedSessionId: _details.sessionId,
          ),
        ),
      );
    },
    onViewOrder: (order) async {
      final id = _details.orderIds[order.code];
      if (id == null) return;
      final index = _details.table.orders.indexWhere(
        (round) => round.code == order.code,
      );
      if (index < 0) return;
      var openOrder = false;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: AppColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
        ),
        builder: (sheetContext) => OrderDetailSheet(
          roundNumber: index + 1,
          order: order,
          history: const [],
          backendReadOnly: true,
          onOpenOrder: () {
            openOrder = true;
            Navigator.pop(sheetContext);
          },
        ),
      );
      if (!context.mounted) return;
      if (openOrder) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute(
            builder: (_) => MainOrderDetailScreen(
              orderId: id,
              branchId: widget.table.branchId,
              repository: widget.repository,
            ),
          ),
        );
      }
      if (!mounted) return;
      try {
        await _details.refresh();
      } on SessionExpiredException {
        if (context.mounted) {
          Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
        }
      }
    },
    totalsBuilder: (table) => Column(
      children: [
        TableTotalCard(
          table: table,
          canManagePayments: false,
          backendReadOnly: true,
          totalOverride: _details.total,
          dueOverride: _details.due,
          note: _details.total == null
              ? 'Chưa có phiên bàn. Không cộng đơn cũ thành bill mới.'
              : 'Xem chi tiết từng lượt để xử lý đơn hàng. In bill và thanh toán QR chưa được mở.',
        ),
        if (_details.sessionId != null &&
            widget.repository.identity.user?.canOperateCounter == true)
          MainSessionCloseButton(
            due: _details.loadError == null ? _details.due : null,
            onClose: () async {
              await widget.repository.closeTableSession(
                _details.sessionId!,
                widget.table.branchId,
              );
              await _details.refresh();
            },
          ),
      ],
    ),
  );
}
