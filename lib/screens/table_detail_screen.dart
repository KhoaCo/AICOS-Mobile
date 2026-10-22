import 'package:flutter/material.dart';

import '../models/demo_table_repository.dart';
import '../models/staff_session.dart';
import '../models/table_model.dart';
import '../models/table_operation.dart';
import '../repositories/demo_session_repository.dart';
import '../repositories/demo_billing_repository.dart';
import '../repositories/demo_order_change_repository.dart';
import '../repositories/demo_table_operations_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/table_detail/bar_status_notices.dart';
import '../widgets/table_detail/bill_payment_sheet.dart';
import '../widgets/table_detail/order_round_card.dart';
import '../widgets/table_detail/order_cancel_dialog.dart';
import '../widgets/table_detail/order_change_notice.dart';
import '../widgets/table_detail/order_detail_sheet.dart';
import '../widgets/table_detail/order_item_change_sheet.dart';
import '../widgets/table_detail/table_detail_action_bar.dart';
import '../widgets/table_detail/table_information_card.dart';
import '../widgets/table_detail/table_total_card.dart';
import '../widgets/table_detail/bill_adjustment_sheet.dart';
import '../widgets/table_detail/split_bill_sheet.dart';
import '../widgets/table_detail/table_operation_history_sheet.dart';
import '../widgets/table_detail/table_target_sheet.dart';
import '../widgets/billing/payment_method_sheet.dart';
import 'create_order_screen.dart';

enum _TableMenuAction {
  moveTable,
  mergeTable,
  splitBill,
  adjustBill,
  operationHistory,
  endSession,
}

class TableDetailScreen extends StatefulWidget {
  const TableDetailScreen({required this.tableCode, super.key});

  final String tableCode;

  @override
  State<TableDetailScreen> createState() => _TableDetailScreenState();
}

class _TableDetailScreenState extends State<TableDetailScreen> {
  final _billing = DemoBillingRepository.instance;
  final _operations = DemoTableOperationsRepository.instance;
  final _orderChanges = DemoOrderChangeRepository.instance;

  bool get _canManagePayments =>
      DemoSessionRepository.instance.can(StaffPermission.paymentConfirm);

  bool get _canManageTableOperations =>
      DemoSessionRepository.instance.can(StaffPermission.tableOperations);

  @override
  Widget build(BuildContext context) {
    final table = DemoTableRepository.instance.findByCode(widget.tableCode);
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
        actions: [
          const CircleAvatar(
            radius: 17,
            backgroundColor: AppColors.primaryFixed,
            child: Icon(Icons.person, color: AppColors.primary, size: 20),
          ),
          if (table.status == TableStatus.occupied)
            PopupMenuButton<_TableMenuAction>(
              tooltip: 'Thao tác bàn',
              icon: const Icon(Icons.more_vert),
              onSelected: (action) => _handleTableAction(table, action),
              itemBuilder: (context) => [
                PopupMenuItem(
                  value: _TableMenuAction.moveTable,
                  enabled: _canManageTableOperations,
                  child: const _TableMenuLabel(
                    icon: Icons.swap_horiz,
                    label: 'Chuyển bàn',
                  ),
                ),
                PopupMenuItem(
                  value: _TableMenuAction.mergeTable,
                  enabled: _canManageTableOperations,
                  child: const _TableMenuLabel(
                    icon: Icons.call_merge,
                    label: 'Ghép bàn',
                  ),
                ),
                PopupMenuItem(
                  value: _TableMenuAction.splitBill,
                  enabled: _canManageTableOperations,
                  child: const _TableMenuLabel(
                    icon: Icons.call_split,
                    label: 'Tách bill',
                  ),
                ),
                PopupMenuItem(
                  value: _TableMenuAction.adjustBill,
                  enabled: _canManageTableOperations,
                  child: const _TableMenuLabel(
                    icon: Icons.edit_document,
                    label: 'Điều chỉnh bill',
                  ),
                ),
                const PopupMenuItem(
                  value: _TableMenuAction.operationHistory,
                  child: _TableMenuLabel(
                    icon: Icons.history,
                    label: 'Lịch sử thao tác',
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: _TableMenuAction.endSession,
                  enabled: _canManageTableOperations && table.unpaidAmount == 0,
                  child: _TableMenuLabel(
                    icon: Icons.stop_circle_outlined,
                    label: table.unpaidAmount == 0
                        ? 'Kết thúc phiên phục vụ'
                        : 'Kết thúc phiên (còn bill chưa thanh toán)',
                    destructive: true,
                  ),
                ),
              ],
            )
          else
            const SizedBox(width: 12),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TableInformationCard(table: table),
            if (_orderChanges.pendingCountForTable(table.code) > 0) ...[
              const SizedBox(height: 10),
              OrderChangeNotice(
                pendingCount: _orderChanges.pendingCountForTable(table.code),
              ),
            ],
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
              OrderRoundCard(
                index: index,
                order: table.orders[index],
                onAction: (action) => _handleOrderAction(
                  index: index,
                  order: table.orders[index],
                  action: action,
                ),
              ),
            ],
            const SizedBox(height: 14),
            TableTotalCard(table: table, canManagePayments: _canManagePayments),
          ],
        ),
      ),
      bottomNavigationBar: table.status == TableStatus.occupied
          ? TableDetailActionBar(
              billActionLabel: _canManagePayments
                  ? 'Bill & thanh toán'
                  : 'Yêu cầu thanh toán',
              onViewBill: () => _showBillPaymentSheet(table),
              onAddItems: () => Navigator.push<void>(
                context,
                MaterialPageRoute(
                  builder: (_) => CreateOrderScreen(tableCode: table.code),
                ),
              ),
            )
          : null,
    );
  }

  Future<void> _handleTableAction(
    TableModel table,
    _TableMenuAction action,
  ) async {
    if (action == _TableMenuAction.moveTable) {
      await _showTargetTable(table, TableTargetMode.move);
      return;
    }
    if (action == _TableMenuAction.mergeTable) {
      await _showTargetTable(table, TableTargetMode.merge);
      return;
    }
    if (action == _TableMenuAction.splitBill) {
      await _showSplitBill(table);
      return;
    }
    if (action == _TableMenuAction.adjustBill) {
      await _showBillAdjustment(table);
      return;
    }
    if (action == _TableMenuAction.operationHistory) {
      await _showOperationHistory(table.code);
      return;
    }
    final data = switch (action) {
      _TableMenuAction.endSession => (
        'Kết thúc phiên phục vụ',
        'Chỉ kết thúc phiên khi toàn bộ bill đã thanh toán. Bàn sẽ chuyển sang trạng thái Chờ dọn.',
        true,
      ),
      _ => throw StateError('Table action was handled separately.'),
    };
    final confirmed = await _showConfirmation(
      title: data.$1,
      message: data.$2,
      confirmLabel: data.$3 ? 'Gửi yêu cầu kết thúc' : 'Ghi nhận thao tác',
      destructive: data.$3,
    );
    if (!confirmed || !mounted) return;
    if (action == _TableMenuAction.endSession) {
      if (_billing.endSession(table.code)) {
        _operations.recordEndSession(table.code);
        setState(() {});
        _showMessage(
          'Đã kết thúc phiên. Bàn ${table.code} chuyển sang Chờ dọn.',
        );
      } else {
        _showMessage(
          'Không thể kết thúc phiên khi vẫn còn bill chưa thanh toán.',
        );
      }
      return;
    }
  }

  Future<void> _showTargetTable(TableModel table, TableTargetMode mode) async {
    final targets = mode == TableTargetMode.move
        ? _operations.moveTargetsFor(table)
        : _operations.mergeTargetsFor(table);
    final targetCode = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) =>
          TableTargetSheet(source: table, targets: targets, mode: mode),
    );
    if (targetCode == null || !mounted) return;
    final isMove = mode == TableTargetMode.move;
    final confirmed = await _showConfirmation(
      title: isMove
          ? 'Chuyển sang bàn $targetCode?'
          : 'Ghép vào bàn $targetCode?',
      message: isMove
          ? 'Toàn bộ phiên, order và bill của ${table.code} sẽ chuyển sang $targetCode. ${table.code} chuyển sang Chờ dọn.'
          : 'Khách, order và bill của ${table.code} sẽ ghép vào $targetCode. ${table.code} chuyển sang Chờ dọn.',
      confirmLabel: isMove ? 'Xác nhận chuyển bàn' : 'Xác nhận ghép bàn',
      destructive: false,
    );
    if (!confirmed || !mounted) return;
    final result = isMove
        ? _operations.moveTable(sourceCode: table.code, targetCode: targetCode)
        : _operations.mergeTables(
            sourceCode: table.code,
            targetCode: targetCode,
          );
    if (!mounted) return;
    if (result == TableOperationResult.success) {
      _showMessage(
        isMove
            ? 'Đã chuyển bàn ${table.code} sang $targetCode.'
            : 'Đã ghép bàn ${table.code} vào $targetCode.',
      );
      Navigator.pushReplacement<void, void>(
        context,
        MaterialPageRoute(
          builder: (_) => TableDetailScreen(tableCode: targetCode),
        ),
      );
      return;
    }
    _showMessage(_operationError(result));
  }

  Future<void> _showSplitBill(TableModel table) async {
    final lines = await showModalBottomSheet<List<SplitBillLine>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => SplitBillSheet(table: table),
    );
    if (lines == null || !mounted) return;
    final result = _operations.createSplitDraft(
      tableCode: table.code,
      lines: lines,
    );
    setState(() {});
    _showMessage(
      result == TableOperationResult.success
          ? 'Đã lưu bản nháp tách bill. Bill hiện tại chưa bị thay đổi.'
          : _operationError(result),
    );
  }

  Future<void> _showBillAdjustment(TableModel table) async {
    final input = await showModalBottomSheet<BillAdjustmentInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => BillAdjustmentSheet(table: table),
    );
    if (input == null || !mounted) return;
    final result = _operations.requestBillAdjustment(
      tableCode: table.code,
      orderCode: input.orderCode,
      amount: input.amount,
      reason: input.reason,
    );
    setState(() {});
    _showMessage(
      result == TableOperationResult.success
          ? 'Đã gửi yêu cầu điều chỉnh. Tổng bill chưa thay đổi khi chưa được duyệt.'
          : _operationError(result),
    );
  }

  Future<void> _showOperationHistory(String tableCode) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => TableOperationHistorySheet(
        tableCode: tableCode,
        records: _operations.historyFor(tableCode),
      ),
    );
  }

  static String _operationError(TableOperationResult result) =>
      switch (result) {
        TableOperationResult.success => 'Thao tác thành công.',
        TableOperationResult.invalidState =>
          'Trạng thái bàn hoặc bill đã thay đổi. Vui lòng kiểm tra lại.',
        TableOperationResult.targetUnavailable =>
          'Bàn đích không còn phù hợp với thao tác này.',
        TableOperationResult.insufficientSeats =>
          'Bàn đích không đủ chỗ cho số khách hiện tại.',
        TableOperationResult.invalidSelection =>
          'Lựa chọn không hợp lệ hoặc đã bao gồm toàn bộ bill.',
      };

  Future<void> _showBillPaymentSheet(TableModel table) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => BillPaymentSheet(
        table: table,
        canManagePayments: _canManagePayments,
        onAction: (action) {
          Navigator.pop(sheetContext);
          _handleBillPaymentAction(action);
        },
      ),
    );
  }

  Future<void> _handleBillPaymentAction(BillPaymentAction action) async {
    if (action.type == BillPaymentActionType.requestPayment) {
      final confirmed = await _showConfirmation(
        title: 'Gửi yêu cầu thanh toán',
        message:
            'Gửi yêu cầu thanh toán cho ${action.order.code} đến Thu ngân? Yêu cầu sẽ ở trạng thái chờ xử lý.',
        confirmLabel: 'Gửi yêu cầu',
        destructive: false,
      );
      if (!confirmed || !mounted) return;
      final result = _billing.requestPayment(
        tableCode: widget.tableCode,
        order: action.order,
      );
      _showBillingResult(
        result,
        success: 'Đã gửi yêu cầu thanh toán ${action.order.code}.',
      );
      return;
    }
    if (action.type == BillPaymentActionType.confirmPayment) {
      await _showPaymentConfirmation(action.order);
      return;
    }

    final data = switch (action.type) {
      BillPaymentActionType.issueAndPrint => (
        'Phát hành & in bill',
        'Phát hành và gửi lệnh in bill cho ${action.order.code}? Mock sẽ hiển thị trạng thái Đang in trước khi hoàn tất.',
        'Gửi lệnh in',
      ),
      BillPaymentActionType.reprint => (
        'In lại bill',
        'Gửi lệnh in lại bill của ${action.order.code}?',
        'Gửi lệnh in lại',
      ),
      BillPaymentActionType.closeBill => (
        'Đóng bill',
        'Đóng bill đã thanh toán của ${action.order.code}? Sau khi đóng sẽ không thể sửa order trực tiếp.',
        'Đóng bill',
      ),
      BillPaymentActionType.confirmPayment => throw StateError(
        'Payment action is handled separately.',
      ),
      BillPaymentActionType.requestPayment => throw StateError(
        'Payment request is handled separately.',
      ),
    };
    final confirmed = await _showConfirmation(
      title: data.$1,
      message: data.$2,
      confirmLabel: data.$3,
      destructive: action.type == BillPaymentActionType.closeBill,
    );
    if (!confirmed || !mounted) return;
    final result = switch (action.type) {
      BillPaymentActionType.issueAndPrint ||
      BillPaymentActionType.reprint => await _billing.issueAndPrint(
        tableCode: widget.tableCode,
        order: action.order,
      ),
      BillPaymentActionType.closeBill => _billing.closeBill(
        tableCode: widget.tableCode,
        order: action.order,
      ),
      _ => BillingActionResult.invalidState,
    };
    if (!mounted) return;
    _showBillingResult(
      result,
      success: '${data.$1} thành công · ${action.order.code}.',
    );
  }

  Future<void> _showPaymentConfirmation(TableOrderRound order) async {
    if (order.bill?.paymentStatus == PaymentStatus.awaitingConfirmation) {
      final confirmed = await _showConfirmation(
        title: 'Xác nhận tiền đã vào?',
        message:
            'Chỉ xác nhận ${order.code} sau khi Thu ngân đã kiểm tra giao dịch QR thực tế.',
        confirmLabel: 'Xác nhận đã nhận tiền',
        destructive: false,
      );
      if (!confirmed || !mounted) return;
      _showBillingResult(
        _billing.confirmPayment(tableCode: widget.tableCode, order: order),
        success: 'Đã xác nhận thanh toán ${order.code}.',
      );
      return;
    }

    final selection = await showModalBottomSheet<PaymentSelection>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceContainerLowest,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => PaymentMethodSheet(order: order),
    );
    if (selection == null || !mounted) return;
    final result = selection.method == PaymentMethod.qr
        ? _billing.requestPayment(tableCode: widget.tableCode, order: order)
        : _billing.confirmPayment(tableCode: widget.tableCode, order: order);
    _showBillingResult(
      result,
      success: selection.method == PaymentMethod.qr
          ? 'Đã tạo yêu cầu QR. Bill đang chờ Thu ngân xác nhận tiền vào.'
          : 'Đã xác nhận thanh toán tiền mặt ${order.code}.',
    );
  }

  void _showBillingResult(
    BillingActionResult result, {
    required String success,
  }) {
    setState(() {});
    _showMessage(switch (result) {
      BillingActionResult.success => success,
      BillingActionResult.duplicate =>
        'Thao tác đang được xử lý, không gửi lại.',
      BillingActionResult.invalidState =>
        'Trạng thái bill đã thay đổi hoặc thao tác không hợp lệ.',
    });
  }

  Future<void> _handleOrderAction({
    required int index,
    required TableOrderRound order,
    required OrderRoundAction action,
  }) async {
    if (action == OrderRoundAction.viewDetails) {
      await _showOrderDetail(index, order);
      return;
    }
    if (action == OrderRoundAction.cancelOrder) {
      final reason = await showDialog<String>(
        context: context,
        builder: (_) => OrderCancelDialog(order: order),
      );
      if (reason == null || !mounted) return;
      final wasDirect = order.cancelOrderMode == OrderChangeMode.direct;
      _showOrderChangeResult(
        _orderChanges.cancelOrder(
          tableCode: widget.tableCode,
          orderCode: order.code,
          reason: reason,
        ),
        success: wasDirect
            ? 'Đã hủy trực tiếp ${order.code}.'
            : 'Đã gửi yêu cầu hủy ${order.code}. Chưa tự hủy order.',
      );
      return;
    }
    final isEdit = action == OrderRoundAction.editItems;
    final input = await showModalBottomSheet<OrderItemChangeInput>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => OrderItemChangeSheet(
        order: order,
        action: isEdit
            ? OrderItemChangeAction.edit
            : OrderItemChangeAction.cancel,
      ),
    );
    if (input == null || !mounted) return;
    final wasDirect = order.itemChangeMode == OrderChangeMode.direct;
    final result = isEdit
        ? _orderChanges.updateItem(
            tableCode: widget.tableCode,
            orderCode: order.code,
            itemIndex: input.itemIndex,
            quantity: input.quantity,
            note: input.note,
            reason: input.reason,
          )
        : _orderChanges.cancelItem(
            tableCode: widget.tableCode,
            orderCode: order.code,
            itemIndex: input.itemIndex,
            reason: input.reason,
          );
    _showOrderChangeResult(
      result,
      success: wasDirect
          ? 'Đã ${isEdit ? 'sửa' : 'hủy'} món trực tiếp trong ${order.code}.'
          : 'Đã gửi yêu cầu ${isEdit ? 'sửa' : 'hủy'} món. Order và bill chưa tự thay đổi.',
    );
  }

  Future<void> _showOrderDetail(int index, TableOrderRound order) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => OrderDetailSheet(
        roundNumber: index + 1,
        order: order,
        history: _orderChanges.historyFor(order.code),
      ),
    );
  }

  void _showOrderChangeResult(
    OrderChangeResult result, {
    required String success,
  }) {
    setState(() {});
    _showMessage(switch (result) {
      OrderChangeResult.success => success,
      OrderChangeResult.invalidState =>
        'Dữ liệu order không hợp lệ hoặc trạng thái vừa thay đổi.',
      OrderChangeResult.locked =>
        'Order đã hoàn thành thanh toán hoặc đã hủy nên không thể sửa.',
      OrderChangeResult.duplicate =>
        'Đã có yêu cầu cùng loại đang chờ xử lý, không gửi trùng.',
    });
  }

  Future<bool> _showConfirmation({
    required String title,
    required String message,
    required String confirmLabel,
    required bool destructive,
  }) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Đóng'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                style: destructive
                    ? FilledButton.styleFrom(backgroundColor: AppColors.error)
                    : null,
                child: Text(confirmLabel),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }
}

class _TableMenuLabel extends StatelessWidget {
  const _TableMenuLabel({
    required this.icon,
    required this.label,
    this.destructive = false,
  });

  final IconData icon;
  final String label;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final color = destructive ? AppColors.error : AppColors.onSurface;
    return Row(
      children: [
        Icon(icon, color: color, size: 19),
        const SizedBox(width: 10),
        Flexible(
          child: Text(
            label,
            maxLines: 2,
            style: TextStyle(color: color, fontSize: 12),
          ),
        ),
      ],
    );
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
