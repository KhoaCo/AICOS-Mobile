import 'package:flutter/material.dart';

import '../models/table_model.dart';
import '../models/table_operation.dart';
import '../controllers/table_detail_controller.dart';
import '../repositories/demo_billing_repository.dart';
import '../repositories/demo_order_change_repository.dart';
import '../repositories/demo_table_operations_repository.dart';
import '../repositories/demo_session_repository.dart';
import '../repositories/table_detail_repository.dart';
import '../services/app_dependencies.dart';
import '../models/authentication_models.dart';
import '../models/session_bill_view.dart';
import '../theme/app_theme.dart';
import '../widgets/table_detail/bill_payment_sheet.dart';
import '../widgets/table_detail/order_round_card.dart';
import '../widgets/table_detail/order_cancel_dialog.dart';
import '../widgets/table_detail/order_change_notice.dart';
import '../widgets/table_detail/order_detail_sheet.dart';
import '../widgets/table_detail/order_item_change_sheet.dart';
import '../widgets/table_detail/table_detail_action_bar.dart';
import '../widgets/table_detail/table_detail_app_bar.dart';
import '../widgets/table_detail/table_information_card.dart';
import '../widgets/table_detail/table_orders_section.dart';
import '../widgets/table_detail/table_session_progress.dart';
import '../widgets/table_detail/table_session_tabs.dart';
import '../widgets/table_detail/table_served_items.dart';
import '../widgets/table_detail/table_session_history.dart';
import '../widgets/table_detail/table_total_card.dart';
import '../widgets/table_detail/bill_adjustment_sheet.dart';
import '../widgets/table_detail/split_bill_sheet.dart';
import '../widgets/table_detail/table_operation_history_sheet.dart';
import '../widgets/table_detail/table_target_sheet.dart';
import '../widgets/billing/payment_method_sheet.dart';
import 'create_order_screen.dart';
import 'session_bill_detail_screen.dart';

class TableDetailScreen extends StatefulWidget {
  const TableDetailScreen({
    required this.tableCode,
    this.repository,
    this.onAddItems,
    this.onViewOrder,
    this.onCancelOrder,
    this.onCancelItems,
    this.totalsBuilder,
    this.allowAddItems = true,
    this.branchLabel,
    this.statusLabel,
    this.billActionLabel,
    this.onTableAction,
    this.availableTableActions,
    this.tableActionNotes = const {},
    this.onViewBill,
    this.canAddItems,
    this.roundFooterBuilder,
    this.progressBuilder,
    this.onPayment,
    this.showPaymentAction = false,
    super.key,
  });

  final String tableCode;
  final TableDetailRepository? repository;
  final Future<void> Function()? onAddItems;
  final Future<void> Function(TableOrderRound)? onViewOrder;
  final Future<void> Function(TableOrderRound)? onCancelOrder;
  final Future<void> Function(TableOrderRound)? onCancelItems;
  final Widget Function(TableModel)? totalsBuilder;
  final bool allowAddItems;
  final String? branchLabel;
  final String? statusLabel;
  final String? billActionLabel;
  final Future<void> Function(TableModel, TableDetailMenuAction)? onTableAction;
  final Set<TableDetailMenuAction>? availableTableActions;
  final Map<TableDetailMenuAction, String> tableActionNotes;
  final VoidCallback? onViewBill;
  final bool Function()? canAddItems;
  final Widget? Function(TableOrderRound)? roundFooterBuilder;
  final Widget Function(TableModel)? progressBuilder;
  final VoidCallback? onPayment;
  final bool showPaymentAction;

  @override
  State<TableDetailScreen> createState() => _TableDetailScreenState();
}

class _TableDetailScreenState extends State<TableDetailScreen> {
  late final TableDetailController _controller;
  bool _openingOrder = false;
  bool _openingBill = false;
  TableSessionTab _tab = TableSessionTab.orders;

  bool get _canManagePayments => _controller.canManagePayments;

  @override
  void initState() {
    super.initState();
    _controller = TableDetailController(
      tableCode: widget.tableCode,
      repository: widget.repository,
    )..addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadDetails());
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_refresh)
      ..dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  Future<void> _loadDetails() async {
    try {
      await _controller.refresh();
    } on SessionExpiredException {
      DemoSessionRepository.instance.clear();
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final table = _controller.table;
    if (table == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Chi tiết bàn')),
        body: const Center(child: Text('Không tìm thấy dữ liệu bàn.')),
      );
    }
    final actionsReady =
        !_controller.isLoading && _controller.loadError == null;
    final canAdd =
        widget.allowAddItems &&
        (widget.canAddItems?.call() ?? true) &&
        table.status != TableStatus.cleaning &&
        (table.status == TableStatus.occupied || widget.onAddItems != null);
    final canViewBill =
        widget.onViewBill != null && table.activeSessionId != null;
    return Scaffold(
      appBar: TableDetailAppBar(
        branchLabel: widget.branchLabel ?? 'AICOS Coffee · Chi nhánh Q.1',
        table: table,
        canManageOperations: widget.onTableAction != null
            ? widget.allowAddItems
            : _controller.canManageTableOperations,
        showActions:
            _controller.supportsMutations || widget.onTableAction != null,
        availableActions: widget.availableTableActions,
        actionNotes: widget.tableActionNotes,
        onBack: () => Navigator.pop(context),
        onSelected: (action) => _handleTableAction(table, action),
      ),
      body: RefreshIndicator(
        onRefresh: _loadDetails,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_controller.isLoading) const LinearProgressIndicator(),
              if (_controller.isLoading) const SizedBox(height: 8),
              if (_controller.loadError case final error?) ...[
                _TableDetailError(message: error, onRetry: _loadDetails),
                const SizedBox(height: 10),
              ],
              TableInformationCard(
                table: table,
                statusLabel: widget.statusLabel,
                unassignedLabel: _controller.supportsMutations
                    ? 'Chưa phân công'
                    : 'Chưa có dữ liệu',
              ),
              if (_controller.pendingOrderChangeCount > 0) ...[
                const SizedBox(height: 10),
                OrderChangeNotice(
                  pendingCount: _controller.pendingOrderChangeCount,
                ),
              ],
              const SizedBox(height: 10),
              widget.progressBuilder?.call(table) ??
                  TableSessionProgress(table: table),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: TableSessionTabs(
                  selected: _tab,
                  orderCount: table.orders.length,
                  onChanged: (tab) => setState(() => _tab = tab),
                ),
              ),
              const SizedBox(height: 14),
              if (_tab == TableSessionTab.orders)
                TableOrdersSection(
                  table: table,
                  readOnly: !_controller.supportsMutations,
                  allowCancellationReview: widget.onCancelOrder != null,
                  allowLineCancellation: widget.onCancelItems != null,
                  roundFooterBuilder: widget.roundFooterBuilder,
                  onAction: (index, order, action) => _handleOrderAction(
                    index: index,
                    order: order,
                    action: action,
                  ),
                ),
              if (_tab == TableSessionTab.served)
                TableServedItems(table: table),
              if (_tab == TableSessionTab.history)
                TableSessionHistory(table: table),
              const SizedBox(height: 14),
              if (widget.totalsBuilder != null)
                widget.totalsBuilder!(table)
              else
                TableTotalCard(
                  table: table,
                  canManagePayments: _canManagePayments,
                  backendReadOnly: !_controller.supportsMutations,
                ),
            ],
          ),
        ),
      ),
      bottomNavigationBar: actionsReady && (canAdd || canViewBill)
          ? TableDetailActionBar(
              billActionLabel: widget.billActionLabel ?? 'Xem hóa đơn',
              onViewBill: widget.onViewBill ?? () => _openBillScreen(table),
              showBillAction: true,
              billActionEnabled: _controller.supportsMutations || canViewBill,
              showPaymentAction: widget.showPaymentAction || _canManagePayments,
              onPayment:
                  widget.onPayment ??
                  (_canManagePayments
                      ? () => _openBillScreen(table, paymentRequested: true)
                      : null),
              showAddItems: canAdd,
              onAddItems: () async {
                if (_openingOrder) return;
                _openingOrder = true;
                try {
                  if (widget.onAddItems != null) {
                    await widget.onAddItems!();
                    if (mounted) await _loadDetails();
                    return;
                  }
                  await Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CreateOrderScreen(
                        tableCode: table.code,
                        initialTable: table,
                        orderRepository: AppDependencies.orders,
                      ),
                    ),
                  );
                  if (mounted) await _loadDetails();
                } finally {
                  _openingOrder = false;
                }
              },
            )
          : null,
    );
  }

  Future<void> _openBillScreen(
    TableModel table, {
    bool paymentRequested = false,
  }) async {
    if (_openingBill) return;
    _openingBill = true;
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => SessionBillDetailScreen(
            repository: _controller.detailRepository,
            paymentRequested: paymentRequested,
            canManageBill: _canManagePayments,
            amountsBuilder: (current) =>
                SessionBillAmounts(total: current.totalAmount),
            canPreviewEstimate: () => _controller.supportsMutations,
            onDemoTools: _controller.supportsMutations
                ? () => _showBillPaymentSheet(_controller.table ?? table)
                : null,
          ),
        ),
      );
      if (mounted) await _loadDetails();
    } finally {
      _openingBill = false;
    }
  }

  Future<void> _handleTableAction(
    TableModel table,
    TableDetailMenuAction action,
  ) async {
    if (widget.onTableAction != null) {
      await widget.onTableAction!(table, action);
      return;
    }
    if (action == TableDetailMenuAction.moveTable) {
      await _showTargetTable(table, TableTargetMode.move);
      return;
    }
    if (action == TableDetailMenuAction.mergeTable) {
      await _showTargetTable(table, TableTargetMode.merge);
      return;
    }
    if (action == TableDetailMenuAction.splitBill) {
      await _showSplitBill(table);
      return;
    }
    if (action == TableDetailMenuAction.adjustBill) {
      await _showBillAdjustment(table);
      return;
    }
    if (action == TableDetailMenuAction.operationHistory) {
      await _showOperationHistory(table.code);
      return;
    }
    final data = switch (action) {
      TableDetailMenuAction.endSession => (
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
    if (action == TableDetailMenuAction.endSession) {
      if (_controller.endSession()) {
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
        ? _controller.moveTargetsFor(table)
        : _controller.mergeTargetsFor(table);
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
        ? _controller.moveTable(targetCode)
        : _controller.mergeTable(targetCode);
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
    final result = _controller.createSplitDraft(lines);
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
    final result = _controller.requestBillAdjustment(
      orderCode: input.orderCode,
      amount: input.amount,
      reason: input.reason,
    );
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
        records: _controller.operationHistory(),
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
      final result = _controller.requestPayment(action.order);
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
      BillPaymentActionType.issueAndPrint || BillPaymentActionType.reprint =>
        await _controller.issueAndPrint(action.order),
      BillPaymentActionType.closeBill => _controller.closeBill(action.order),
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
        _controller.confirmPayment(order),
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
        ? _controller.requestPayment(order)
        : _controller.confirmPayment(order);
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
      if (widget.onCancelOrder != null) {
        await widget.onCancelOrder!(order);
        await _loadDetails();
        return;
      }
      final reason = await showDialog<String>(
        context: context,
        builder: (_) => OrderCancelDialog(order: order),
      );
      if (reason == null || !mounted) return;
      final wasDirect = order.cancelOrderMode == OrderChangeMode.direct;
      _showOrderChangeResult(
        _controller.cancelOrder(order: order, reason: reason),
        success: wasDirect
            ? 'Đã hủy trực tiếp ${order.code}.'
            : 'Đã gửi yêu cầu hủy ${order.code}. Chưa tự hủy order.',
      );
      return;
    }
    if (action == OrderRoundAction.cancelItems &&
        widget.onCancelItems != null) {
      await widget.onCancelItems!(order);
      await _loadDetails();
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
        ? _controller.updateItem(
            order: order,
            itemIndex: input.itemIndex,
            quantity: input.quantity,
            note: input.note,
            reason: input.reason,
          )
        : _controller.cancelItem(
            order: order,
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
    if (widget.onViewOrder != null) {
      await widget.onViewOrder!(order);
      return;
    }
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
        history: _controller.orderHistory(order.code),
      ),
    );
  }

  void _showOrderChangeResult(
    OrderChangeResult result, {
    required String success,
  }) {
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

class _TableDetailError extends StatelessWidget {
  const _TableDetailError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.errorContainer,
    borderRadius: BorderRadius.circular(12),
    child: Padding(
      padding: const EdgeInsets.all(10),
      child: Row(
        children: [
          const Icon(Icons.cloud_off_outlined, color: AppColors.error),
          const SizedBox(width: 8),
          Expanded(child: Text(message, style: const TextStyle(fontSize: 11))),
          TextButton(onPressed: onRetry, child: const Text('Thử lại')),
        ],
      ),
    ),
  );
}
