import 'package:flutter/material.dart';

import '../models/demo_table_repository.dart';
import '../models/staff_session.dart';
import '../models/table_model.dart';
import '../repositories/demo_session_repository.dart';
import '../repositories/demo_billing_repository.dart';
import '../theme/app_theme.dart';
import '../widgets/table_detail/bar_status_notices.dart';
import '../widgets/table_detail/bill_payment_sheet.dart';
import '../widgets/table_detail/order_round_card.dart';
import '../widgets/table_detail/table_detail_action_bar.dart';
import '../widgets/table_detail/table_information_card.dart';
import '../widgets/table_detail/table_total_card.dart';
import '../widgets/billing/payment_method_sheet.dart';
import 'create_order_screen.dart';

enum _TableMenuAction {
  moveTable,
  mergeTable,
  splitBill,
  adjustBill,
  endSession,
}

class TableDetailScreen extends StatefulWidget {
  const TableDetailScreen({required this.tableCode, super.key});

  final String tableCode;

  @override
  State<TableDetailScreen> createState() => _TableDetailScreenState();
}

class _TableDetailScreenState extends State<TableDetailScreen> {
  final Set<String> _pendingOperations = {};
  final _billing = DemoBillingRepository.instance;

  bool get _canManagePayments =>
      DemoSessionRepository.instance.can(StaffPermission.paymentConfirm);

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
                const PopupMenuItem(
                  value: _TableMenuAction.moveTable,
                  child: _TableMenuLabel(
                    icon: Icons.swap_horiz,
                    label: 'Chuyển bàn',
                  ),
                ),
                const PopupMenuItem(
                  value: _TableMenuAction.mergeTable,
                  child: _TableMenuLabel(
                    icon: Icons.call_merge,
                    label: 'Ghép bàn',
                  ),
                ),
                const PopupMenuItem(
                  value: _TableMenuAction.splitBill,
                  child: _TableMenuLabel(
                    icon: Icons.call_split,
                    label: 'Tách bill',
                  ),
                ),
                const PopupMenuItem(
                  value: _TableMenuAction.adjustBill,
                  child: _TableMenuLabel(
                    icon: Icons.edit_document,
                    label: 'Điều chỉnh bill',
                  ),
                ),
                const PopupMenuDivider(),
                PopupMenuItem(
                  value: _TableMenuAction.endSession,
                  enabled: table.unpaidAmount == 0,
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
            if (_pendingOperations.isNotEmpty) ...[
              const SizedBox(height: 10),
              _PendingOperationsNotice(operations: _pendingOperations),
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
    final data = switch (action) {
      _TableMenuAction.moveTable => (
        'Chuyển bàn',
        'Chọn bàn đích sẽ được triển khai khi nối API. Hiện tại chỉ ghi nhận thao tác trong UI.',
        false,
      ),
      _TableMenuAction.mergeTable => (
        'Ghép bàn',
        'Việc ghép phiên và bill cần Backend kiểm tra bàn đích trước khi thực hiện.',
        false,
      ),
      _TableMenuAction.splitBill => (
        'Tách bill',
        'Chỉ các món chưa đóng bill mới được đưa vào yêu cầu tách bill.',
        false,
      ),
      _TableMenuAction.adjustBill => (
        'Điều chỉnh bill',
        'Thu ngân có thể lập yêu cầu điều chỉnh bill. Các thay đổi cần quyền quản lý vẫn ở trạng thái chờ duyệt.',
        false,
      ),
      _TableMenuAction.endSession => (
        'Kết thúc phiên phục vụ',
        'Chỉ kết thúc phiên khi toàn bộ bill đã thanh toán. UI chỉ ghi nhận yêu cầu chờ Backend, không tự đóng phiên.',
        true,
      ),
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
    _recordPending('${data.$1} · bàn ${table.code}');
  }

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
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text('Chi tiết ${order.code}'),
          content: Text(
            'Lượt ${index + 1} · ${order.itemCount} món\n'
            'Bar: ${order.barStatus.label}\n'
            'Tổng tiền: ${_formatMoney(order.amount)}',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Đóng'),
            ),
          ],
        ),
      );
      return;
    }

    final mode = action == OrderRoundAction.cancelOrder
        ? order.cancelOrderMode
        : order.itemChangeMode;
    if (mode == OrderChangeMode.locked) return;
    final actionLabel = switch (action) {
      OrderRoundAction.editItems => 'sửa món',
      OrderRoundAction.cancelItems => 'hủy món',
      OrderRoundAction.cancelOrder => 'hủy order',
      OrderRoundAction.viewDetails => 'xem chi tiết',
    };
    final message = switch (mode) {
      OrderChangeMode.direct =>
        'Order chưa gửi Bar nên có thể $actionLabel trực tiếp trong mock state.',
      OrderChangeMode.requestBar =>
        'Order đã gửi Bar. Thao tác này chỉ tạo yêu cầu $actionLabel và chờ Bar xử lý.',
      OrderChangeMode.requiresApproval =>
        'Bar đang pha chế. Yêu cầu $actionLabel cần Bar hoặc quản lý xác nhận.',
      OrderChangeMode.permissionOnly =>
        'Order đã hoàn thành. Chỉ gửi yêu cầu điều chỉnh nếu tài khoản có quyền phù hợp.',
      OrderChangeMode.locked => '',
    };
    final confirmed = await _showConfirmation(
      title: '${_capitalize(actionLabel)} ${order.code}?',
      message: message,
      confirmLabel: mode == OrderChangeMode.direct
          ? _capitalize(actionLabel)
          : 'Gửi yêu cầu',
      destructive:
          action == OrderRoundAction.cancelItems ||
          action == OrderRoundAction.cancelOrder,
    );
    if (!confirmed || !mounted) return;
    final stateLabel = mode == OrderChangeMode.direct
        ? 'Thao tác mock'
        : 'Yêu cầu đang chờ duyệt';
    _recordPending('$stateLabel: ${_capitalize(actionLabel)} ${order.code}');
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

  void _recordPending(String operation) {
    setState(() => _pendingOperations.add(operation));
    _showMessage('$operation. Chưa có xác nhận từ Backend/Bar.');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  static String _capitalize(String value) =>
      '${value[0].toUpperCase()}${value.substring(1)}';

  static String _formatMoney(int value) =>
      '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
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

class _PendingOperationsNotice extends StatelessWidget {
  const _PendingOperationsNotice({required this.operations});

  final Set<String> operations;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.secondaryFixed.withValues(alpha: .45),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.secondaryContainer),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.pending_actions,
            color: AppColors.secondary,
            size: 19,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'THAO TÁC ĐANG CHỜ XỬ LÝ',
                  style: TextStyle(
                    color: AppColors.secondary,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                for (final operation in operations)
                  Text(
                    '• $operation',
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 10,
                      height: 1.4,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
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
