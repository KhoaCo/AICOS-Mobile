import 'package:flutter/material.dart';

import '../models/main_operations.dart';
import '../models/table_model.dart';
import '../models/authentication_models.dart';
import '../models/session_bill_view.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/main_table_detail_repository.dart';
import '../repositories/main_session_payment_review_repository.dart';
import '../repositories/main_session_bill_repository.dart';
import '../widgets/table_detail/main_table_serve_button.dart';
import '../widgets/table_detail/table_total_card.dart';
import '../widgets/table_detail/table_session_progress.dart';
import '../services/kitchen_refresh_channel.dart';
import '../widgets/table_detail/table_realtime_scope.dart';
import '../widgets/billing/main_session_close_button.dart';
import '../widgets/table_detail/table_detail_app_bar.dart';
import '../widgets/table_detail/main_table_action_handler.dart';
import '../widgets/table_detail/order_detail_sheet.dart';
import '../theme/app_theme.dart';
import 'create_order_screen.dart';
import 'main_order_detail_screen.dart';
import 'table_detail_screen.dart';
import 'session_bill_detail_screen.dart';
import 'main_order_cancellation_screen.dart';
import 'main_order_line_cancellation_screen.dart';
import '../models/pending_table_transfer.dart';
import '../widgets/table_detail/table_transfer_recovery_card.dart';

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
  late final _paymentReview = MainSessionPaymentReviewRepository(_details);
  bool _openingBill = false;
  bool _tableActionBusy = false;
  PendingTableTransfer? get _pendingTransfer =>
      widget.repository.tableTransfers.pendingForTable(widget.table.id);
  Future<void> _transferred(MainDiningTable target) async {
    final fresh = await widget.repository.table(target.id, target.branchId);
    if (!mounted) return;
    await Navigator.pushReplacement<void, void>(
      context,
      MaterialPageRoute(
        builder: (_) => MainTableDetailScreen(
          table: fresh,
          repository: widget.repository,
          branchName: widget.branchName,
        ),
      ),
    );
  }

  Future<void> _tableAction(TableDetailMenuAction action) async {
    if (_tableActionBusy) return;
    if (action == TableDetailMenuAction.endSession) {
      _showBill();
      return;
    }
    setState(() => _tableActionBusy = true);
    try {
      await _actions.run(context, action, _transferred);
    } finally {
      if (mounted) setState(() => _tableActionBusy = false);
    }
  }

  Future<void> _refresh() async {
    try {
      await _details.refresh();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    }
  }

  void _showBill({bool paymentRequested = false}) async {
    if (_openingBill || _details.sessionId == null) return;
    _openingBill = true;
    final payments = MainSessionBillRepository(
      widget.repository,
      _details.sessionId!,
      widget.table.branchId,
    );
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => SessionBillDetailScreen(
            repository: _details,
            payments: payments,
            paymentRequested: paymentRequested,
            canManageBill:
                widget.repository.identity.user?.canOperateCounter == true,
            branchName: widget.branchName,
            staffName: widget.repository.identity.user?.fullName,
            canPreviewEstimate: () => _details.sessionVerified,
            onReviewPayments: _paymentReview.load,
            amountsBuilder: (_) => SessionBillAmounts(
              total: _details.loadError == null ? _details.total : null,
              paid: _details.loadError == null ? _details.paid : null,
              due: _details.loadError == null ? _details.due : null,
            ),
            onViewOrder: (round) async {
              final id = _details.orderIds[round.code];
              if (id == null) return;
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
            },
            footerBuilder: (_) =>
                widget.repository.identity.user?.canOperateCounter == true
                ? MainSessionCloseButton(
                    blockedReason:
                        'Chưa thể xác minh đủ điều kiện đóng phiên. Không cần thu tiền lại nếu khách đã thanh toán.',
                    due: _details.loadError == null ? _details.due : null,
                    onClose: () => widget.repository.closeTableSession(
                      _details.sessionId!,
                      widget.table.branchId,
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ),
      );
      if (mounted) await _refresh();
      if (mounted && payments.closedConfirmed) Navigator.pop(context);
    } finally {
      payments.dispose();
      _openingBill = false;
    }
  }

  Widget? _roundFooter(TableOrderRound round) {
    final id = _details.orderIds[round.code];
    if (id == null ||
        _details.sessionId == null ||
        !_details.sessionVerified ||
        _details.loadError != null ||
        round.isCancelled) {
      return null;
    }
    if (round.fulfillmentMode != 'WholeOrder') {
      return TextButton.icon(
        icon: const Icon(Icons.local_cafe_outlined),
        label: const Text('Phục vụ từng ly'),
        onPressed: () async {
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
          if (mounted) await _refresh();
        },
      );
    }
    if (widget.repository.identity.user?.canOperateCounter != true ||
        _details.operationOrders[id]?.canDeliver != true) {
      return null;
    }
    return MainTableServeButton(
      key: ValueKey('serve-$id'),
      orderCode: round.code,
      onConfirm: () => _details.serveRound(round.code),
    );
  }

  @override
  Widget build(BuildContext context) => TableRealtimeScope(
    createChannel:
        const bool.fromEnvironment('AICOS_MAIN_API', defaultValue: true) &&
            widget.repository.identity.user?.canOperateCounter == true
        ? (onHint) => SignalRKitchenRefreshChannel(
            identity: widget.repository.identity,
            branchId: widget.table.branchId,
            onHint: onHint,
          )
        : null,
    enabled: () => !_details.isLoading,
    onRefresh: _refresh,
    child: AnimatedBuilder(
      animation: _details,
      builder: (_, _) => TableDetailScreen(
        tableCode: widget.table.code,
        branchLabel: widget.branchName == null
            ? 'AICOS Coffee'
            : 'AICOS Coffee · ${widget.branchName}',
        statusLabel: !_details.diningTable.canOrder
            ? _details.diningTable.statusLabel
            : null,
        billActionLabel: 'Xem hóa đơn',
        onViewBill: _showBill,
        showPaymentAction:
            _details.sessionId != null &&
            widget.repository.identity.user?.canOperateCounter == true,
        onPayment: () => _showBill(paymentRequested: true),
        progressBuilder: (table) => Column(
          children: [
            if (_pendingTransfer case final pending?)
              TableTransferRecoveryCard(
                pending: pending,
                busy: _tableActionBusy,
                onVerify: () => _tableAction(TableDetailMenuAction.moveTable),
                onHistory: () =>
                    _tableAction(TableDetailMenuAction.operationHistory),
              ),
            TableSessionProgress(
              table: table,
              paid: _details.loadError == null && _details.sessionVerified
                  ? _details.paid
                  : null,
              due: _details.loadError == null && _details.sessionVerified
                  ? _details.due
                  : null,
            ),
            if (widget.repository.identity.user?.canOperateCounter == true)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    if (_details.sessionId != null)
                      OutlinedButton.icon(
                        onPressed:
                            _tableActionBusy ||
                                _details.isLoading ||
                                _details.checkoutLocked ||
                                !_details.sessionVerified
                            ? null
                            : () =>
                                  _tableAction(TableDetailMenuAction.moveTable),
                        icon: const Icon(Icons.swap_horiz),
                        label: const Text('Chuyển bàn'),
                      ),
                    OutlinedButton.icon(
                      onPressed: _tableActionBusy
                          ? null
                          : () => _tableAction(
                              TableDetailMenuAction.operationHistory,
                            ),
                      icon: const Icon(Icons.history),
                      label: const Text('Lịch sử chuyển'),
                    ),
                    if (_details.sessionId != null)
                      const Tooltip(
                        message:
                            'Hệ thống chuyển món V2 đang được kiểm thử cô lập. Chưa bật trên dữ liệu đang dùng.',
                        child: OutlinedButton(
                          onPressed: null,
                          child: Text('Chuyển món · Chưa bật'),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
        canAddItems: () =>
            _pendingTransfer == null &&
            _details.sessionId != null &&
            _details.diningTable.canOrder &&
            !_details.checkoutLocked,
        roundFooterBuilder: _roundFooter,
        onCancelOrder:
            widget.repository.identity.user?.canOperateCounter == true
            ? (order) async {
                final id = _details.orderIds[order.code];
                final session = _details.sessionId;
                if (id == null || session == null) return;
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MainOrderCancellationScreen(
                      repository: widget.repository.orderCancellation(
                        id,
                        session,
                        widget.table.branchId,
                      ),
                    ),
                  ),
                );
                await _refresh();
              }
            : null,
        onCancelItems:
            widget.repository.identity.user?.canOperateCounter == true
            ? (order) async {
                final id = _details.orderIds[order.code];
                final session = _details.sessionId;
                if (id == null || session == null) return;
                await Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => MainOrderLineCancellationScreen(
                      repository: widget.repository.orderLineCancellation(
                        id,
                        session,
                        widget.table.branchId,
                      ),
                    ),
                  ),
                );
                await _refresh();
              }
            : null,
        repository: _details,
        availableTableActions: {
          TableDetailMenuAction.moveTable,
          TableDetailMenuAction.operationHistory,
          TableDetailMenuAction.mergeTable,
          TableDetailMenuAction.splitBill,
          TableDetailMenuAction.adjustBill,
          TableDetailMenuAction.endSession,
        },
        tableActionNotes: const {
          TableDetailMenuAction.mergeTable: 'Giữ hóa đơn riêng',
          TableDetailMenuAction.splitBill: 'Nhóm nháp',
          TableDetailMenuAction.adjustBill: 'Theo phiên',
        },
        onTableAction: (_, action) => _tableAction(action),
        allowAddItems:
            widget.repository.identity.user?.canOperateCounter == true,
        onAddItems: () async {
          final expectedSession = _details.sessionId;
          await _details.refresh();
          if (!context.mounted) return;
          if (_details.loadError != null ||
              _details.checkoutLocked ||
              !_details.diningTable.canOrder ||
              expectedSession == null ||
              _details.sessionId != expectedSession) {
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
                // The open session already told Backend how many guests it has; reuse that, never invent one.
                knownGuestCount: _details.table.guestCount > 0
                    ? _details.table.guestCount
                    : null,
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
              Navigator.pushNamedAndRemoveUntil(
                context,
                '/login',
                (_) => false,
              );
            }
          }
        },
        totalsBuilder: (table) => TableTotalCard(
          table: table,
          canManagePayments: false,
          backendReadOnly: true,
          totalOverride: _details.loadError == null ? _details.total : null,
          dueOverride: _details.loadError == null ? _details.due : null,
          subtotalOverride: _details.loadError == null
              ? _details.subtotal
              : null,
          discountOverride: _details.loadError == null
              ? _details.discount
              : null,
        ),
      ),
    ),
  );
}
