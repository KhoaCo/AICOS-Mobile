import 'package:flutter/material.dart';
import '../navigation/cash_precheck_navigation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/main_settlement.dart';
import '../repositories/main_operations_repository.dart';
import '../widgets/serving/main_order_detail_view.dart';
import '../widgets/serving/main_cup_serving_panel.dart';
import '../repositories/main_cup_serving_repository.dart';
import '../models/main_cash_payment.dart';
import '../repositories/main_cash_payment_repository.dart';
import '../services/main_backend_client.dart';
import '../widgets/billing/main_cash_payment_dialog.dart';
import '../widgets/billing/payment_method_sheet.dart'
    show PaymentMethod, PaymentSelection;
import 'bill_payment_screen.dart';
import 'takeaway_qr_payment_screen.dart';
import '../repositories/main_transfer_qr.dart';
import '../repositories/main_takeaway_qr_repository.dart';
import '../navigation/order_session_bill_navigation.dart';
import '../repositories/main_session_bill_repository.dart';
import '../widgets/billing/cashier_order_action_bar.dart';
import '../widgets/billing/main_payment_history.dart';
import '../services/takeaway_receipt_document.dart';
import '../repositories/customer_receipt_repository.dart';
import '../widgets/billing/takeaway_receipt_preview.dart';
import '../widgets/serving/operational_refresh_scope.dart';
import '../widgets/billing/session_bill_history_view.dart';

class MainOrderDetailScreen extends StatefulWidget {
  const MainOrderDetailScreen({
    required this.orderId,
    required this.branchId,
    required this.repository,
    super.key,
  });
  final String orderId, branchId;
  final MainOperationsRepository repository;
  @override
  State<MainOrderDetailScreen> createState() => _MainOrderDetailState();
}

class _MainOrderDetailState extends State<MainOrderDetailScreen> {
  MainOrder? _order;
  List<JsonObject> _payments = [];
  MainSettlement? _settlement;
  String? _settlementError;
  String? _paymentHistoryError;
  String? _error;
  bool _busy = false;
  late final _cash = MainCashPaymentRepository(widget.repository);
  MainCashAttempt? _cashAttempt;
  MainCashReceipt? _cashReceipt;
  MainSessionBillRepository? _sessionBill;
  late final _qr = MainTakeawayQrRepository(
    widget.repository.identity,
    widget.orderId,
    widget.branchId,
    providerCode: 'PayOS',
  );
  @override
  void dispose() {
    _sessionBill?.dispose();
    _qr.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (failure) {
      if (mounted) {
        setState(
          () => _error = failure is AuthenticationException
              ? failure.message
              : 'Không tải được chi tiết đơn. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _read() async {
    final order = await widget.repository.order(widget.orderId);
    if (order.branchId != widget.branchId) {
      throw const AuthenticationException(
        'Đơn không thuộc chi nhánh đang xem.',
      );
    }
    if (mounted) {
      setState(() {
        _order = order;
        _payments = [];
        _settlement = null;
        _settlementError = null;
        _paymentHistoryError = null;
      });
    }
    if (order.type == 'DineIn') {
      if (_sessionBill?.sessionId != order.sessionId) {
        _sessionBill?.dispose();
        _sessionBill = order.sessionId == null
            ? null
            : MainSessionBillRepository(
                widget.repository,
                order.sessionId!,
                widget.branchId,
              );
      }
      await _sessionBill?.refresh();
      if (mounted) setState(() {});
      return;
    }
    if (widget.repository.identity.user?.canOperateCounter == true) {
      await _qr.refresh();
      if (mounted) setState(() {});
    }
    try {
      final payments = await widget.repository.payments(
        widget.orderId,
        widget.branchId,
      );
      final names = await widget.repository.actors.names(
        payments.map((p) => p['cashierUserId']).whereType<String>(),
      );
      for (final payment in payments) {
        payment['cashierName'] = names[payment['cashierUserId']];
      }
      if (mounted) setState(() => _payments = payments);
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      if (mounted) {
        setState(
          () => _paymentHistoryError =
              'Đã tải chi tiết món. Chưa tải được lịch sử thanh toán; vui lòng làm mới.',
        );
      }
      return;
    }
    try {
      final snapshot = await widget.repository.settlement(
        widget.orderId,
        widget.branchId,
      );
      if (mounted) setState(() => _settlement = snapshot);
    } on SessionExpiredException {
      rethrow;
    } catch (_) {
      if (mounted) {
        setState(
          () => _settlementError =
              'Chưa tải được kết quả đối soát. Vui lòng thử lại.',
        );
      }
    }
  }

  Future<void> _load() => _run(_read);
  Future<void> _openQr() => _run(() async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => TakeawayQrPaymentScreen(repository: _qr),
      ),
    );
    if (mounted) await _read();
  });
  Future<void> _openBill() => _run(() async {
    final fresh = await widget.repository.order(widget.orderId);
    if (!mounted) return;
    await openOrderSessionBill(
      context,
      fresh,
      widget.repository,
      onViewOrder: (id) => Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => MainOrderDetailScreen(
            orderId: id,
            branchId: widget.branchId,
            repository: widget.repository,
          ),
        ),
      ),
    );
    if (mounted) await _read();
  });

  Future<void> _receipt(bool paid) => _run(() async {
    await _read();
    if (!mounted || _order == null || _paymentHistoryError != null && paid) {
      return;
    }
    final transfer = paid
        ? null
        : await fetchTransferQr(
            widget.repository.identity,
            widget.branchId,
            _transferContent(_order!),
          );
    final document = TakeawayReceiptDocument(
      _order!,
      _payments,
      _settlement,
      paid: paid,
      bankQrPayload: paid ? null : _qr.bankQrPayload,
      transferQrPayload: transfer?.payload,
      transferQrContent: transfer?.content,
    );
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FractionallySizedBox(
        heightFactor: .92,
        child: TakeawayReceiptPreview(
          document: document,
          reloadDocument: () async {
            await _read();
            if (_order == null ||
                _paymentHistoryError != null ||
                _settlementError != null) {
              throw const AuthenticationException(
                'Chưa xác minh đủ dữ liệu để in.',
              );
            }
            return TakeawayReceiptDocument(
              _order!,
              _payments,
              _settlement,
              paid: paid,
              bankQrPayload: paid ? null : _qr.bankQrPayload,
              transferQrPayload: paid
                  ? null
                  : (await fetchTransferQr(
                      widget.repository.identity,
                      widget.branchId,
                      _transferContent(_order!),
                    ))?.payload,
              transferQrContent: paid ? null : _transferContent(_order!),
              store: await loadReceiptStore(
                widget.repository.identity,
                widget.branchId,
              ),
            );
          },
        ),
      ),
    );
  });

  Future<void> _history() => _run(() async {
    if (_order?.type == 'DineIn') {
      if (_sessionBill == null) {
        throw const AuthenticationException(
          'Chưa có phiên hóa đơn được xác minh.',
        );
      }
      final history = await _sessionBill!.history();
      if (mounted) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => FractionallySizedBox(
            heightFactor: .8,
            child: SessionBillHistoryView(history: history),
          ),
        );
      }
    } else {
      await _read();
      if (mounted) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => FractionallySizedBox(
            heightFactor: .8,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Lịch sử thanh toán'),
                if (_paymentHistoryError != null)
                  Text(_paymentHistoryError!)
                else
                  MainPaymentHistory(
                    showActions: false,
                    payments: _payments,
                    settlement: _settlement,
                  ),
              ],
            ),
          ),
        );
      }
    }
  });

  /// "AICOS <6 ký tự cuối mã đơn>": short enough for any bank app and enough for the cashier to match the transfer to the order.
  String _transferContent(MainOrder order) =>
      'AICOS ${order.code.split('-').last}';

  Future<void> _collectCash() async {
    if (_busy) return;
    if (_cashAttempt == null) {
      MainOrder? fresh;
      ({String payload, String content})? transfer;
      var prechecked = false;
      await _run(() async {
        if (!mounted) return;
        prechecked = await ensureCashPrecheck(
          context,
          widget.repository,
          widget.branchId,
        );
        if (prechecked) {
          fresh = await _cash.prepare(widget.orderId, widget.branchId);
          transfer = await fetchTransferQr(
            widget.repository.identity,
            widget.branchId,
            _transferContent(fresh!),
          );
        }
      });
      if (!mounted || fresh == null || !prechecked) return;
      final selection = await Navigator.push<PaymentSelection>(
        context,
        MaterialPageRoute(
          builder: (_) => BillPaymentScreen(
            amount: fresh!.amount,
            title: 'Đơn mang về',
            reference: fresh!.code,
            takeaway: true,
            qrAvailable: _qr.available && !_qr.released,
            transferAvailable: transfer != null,
            statusLabel: fresh!.paymentLabel,
            precheck: () =>
                ensureCashPrecheck(context, widget.repository, widget.branchId),
          ),
        ),
      );
      if (selection?.method == PaymentMethod.qr) {
        await _openQr();
        return;
      }
      final tendered = selection?.cashReceived;
      if (!mounted || tendered == null) return;
      final cashier = widget.repository.identity.user;
      if (cashier == null) return;
      _cashAttempt = MainCashAttempt(
        orderId: fresh!.id,
        branchId: widget.branchId,
        cashierId: cashier.id,
        amount: fresh!.amount,
        tendered: tendered,
        transfer: selection?.method == PaymentMethod.transfer,
      );
    } else {
      if (!await confirmCashRetry(context, _cashAttempt!) || !mounted) return;
    }
    await _run(() async {
      try {
        final receipt = await _cash.record(_cashAttempt!);
        if (!mounted) return;
        setState(() {
          _cashReceipt = receipt;
          _cashAttempt = null;
        });
      } on MainBackendException catch (error) {
        if ({400, 403, 404, 409, 422}.contains(error.statusCode)) {
          _cashAttempt = null;
        }
        // Read status after a rejection; never create another confirmation automatically.
        try {
          await _read();
        } on SessionExpiredException {
          rethrow;
        } catch (_) {
          /* Keep current order and confirmation. */
        }
        rethrow;
      }
      try {
        await _read();
      } on SessionExpiredException {
        rethrow;
      } catch (_) {
        if (mounted) {
          setState(
            () => _error =
                'Đã ghi nhận tiền mặt. Chưa tải lại được trạng thái đơn, vui lòng làm mới.',
          );
        }
      }
    });
  }

  Future<void> _deliver() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Khách đã nhận đủ món?'),
        content: const Text(
          'Thao tác này xác nhận giao món, không xác nhận thanh toán.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Đã giao món'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await widget.repository.deliver(widget.orderId);
      await _read();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Chi tiết đơn hàng'),
      actions: [
        IconButton(
          tooltip: 'Cập nhật đơn hàng',
          onPressed: _busy ? null : _load,
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: OperationalRefreshScope(
      enabled: () => !_busy,
      onRefresh: _load,
      child: MainOrderDetailView(
        billStatusLabel: _order?.type == 'DineIn'
            ? _sessionBill?.bill?.label ?? 'Chưa xác minh hóa đơn phiên'
            : null,
        billMessage: _order?.type == 'DineIn'
            ? _sessionBill?.error ??
                  'Thanh toán chung một Bill theo phiên; giá trị bên dưới chỉ của lượt gọi món này.'
            : null,
        onRefresh: _load,
        cupServing: _order?.fulfillmentMode == 'CupV1'
            ? MainCupServingPanel(
                orderId: widget.orderId,
                repository: MainCupServingRepository(
                  widget.repository.identity,
                ),
              )
            : null,
        order: _order,
        payments: _payments,
        settlement: _settlement,
        settlementError: _settlementError,
        paymentHistoryError: _paymentHistoryError,
        busy: _busy,
        error: _error,
        cashPending: _cashAttempt != null,
        cashReceipt: _cashReceipt,
        onCash:
            widget.repository.identity.user?.canOperateCounter == true &&
                _cashReceipt == null &&
                (_cashAttempt != null ||
                    (_order?.canCollectCash == true &&
                        _settlement?.state == 'AwaitingPayment' &&
                        _settlement?.netReceived == 0))
            ? _collectCash
            : null,
        onDeliver:
            _order?.canDeliver == true &&
                widget.repository.identity.user?.canOperateCounter == true
            ? _deliver
            : null,
      ),
    ),
    bottomNavigationBar: _order == null
        ? null
        : CashierOrderActionBar(
            onQr:
                !_busy &&
                    _cashAttempt == null &&
                    _cashReceipt == null &&
                    _order!.type == 'Takeaway' &&
                    widget.repository.identity.user?.canOperateCounter ==
                        true &&
                    _qr.state != 'Confirmed' &&
                    _qr.state != 'Released'
                ? _openQr
                : null,
            cashPending: _cashAttempt != null,
            dineIn: _order!.type == 'DineIn',
            onHistory: _busy ? null : _history,
            onBill: _busy || _order!.sessionId == null ? null : _openBill,
            onEstimate:
                _busy ||
                    _order!.isVoid ||
                    _order!.paymentStatus != 'Unpaid' ||
                    _settlement?.state != 'AwaitingPayment' ||
                    widget.repository.identity.user?.canOperateCounter != true
                ? null
                : () => _receipt(false),
            onPay:
                _busy ||
                    widget.repository.identity.user?.canOperateCounter !=
                        true ||
                    !(_cashAttempt != null ||
                        _order!.canCollectCash &&
                            _settlement?.state == 'AwaitingPayment' &&
                            _settlement?.netReceived == 0)
                ? null
                : _collectCash,
            onInvoice:
                _cashAttempt == null &&
                    _order!.paymentStatus == 'Paid' &&
                    _settlement?.state == 'Settled' &&
                    widget.repository.identity.user?.canOperateCounter == true
                ? (_busy ? null : () => _receipt(true))
                : null,
          ),
  );
}
