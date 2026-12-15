import 'package:flutter/material.dart';
import '../utils/display_formatters.dart';
import '../navigation/cash_precheck_navigation.dart';

import '../models/authentication_models.dart';
import '../models/session_bill_view.dart';
import '../models/session_payment_review.dart';
import '../models/table_model.dart';
import '../repositories/table_detail_repository.dart';
import '../repositories/main_session_bill_repository.dart';
import 'main_session_discount_screen.dart';
import '../widgets/billing/no_charge_close_card.dart';
import '../widgets/billing/session_bill_backend_panel.dart';
import '../widgets/billing/bill_page_header.dart';
import '../repositories/customer_receipt_repository.dart';
import '../services/session_estimate_document.dart';
import 'bill_payment_screen.dart';
import 'session_qr_payment_screen.dart';
import '../widgets/billing/session_paid_invoice_preview.dart';
import '../widgets/billing/session_bill_history_view.dart';
import '../repositories/main_split_bill_repository.dart';
import 'main_split_bill_screen.dart';
import '../widgets/billing/payment_method_sheet.dart'
    show PaymentMethod, PaymentSelection;
import '../widgets/billing/session_bill_action_bar.dart';
import '../widgets/billing/session_bill_content.dart';
import '../widgets/billing/session_bill_estimate_preview.dart';
import '../widgets/billing/session_payment_review_panel.dart';
import '../widgets/serving/operational_refresh_scope.dart';
import '../widgets/table_detail/order_detail_sheet.dart';

/// Session bill presentation with feature-gated, bill-scoped Payments commands.
/// The parent owns the repository; opening this route never creates a bill.
class SessionBillDetailScreen extends StatefulWidget {
  const SessionBillDetailScreen({
    required this.repository,
    this.amountsBuilder,
    this.footerBuilder,
    this.onViewOrder,
    this.canPreviewEstimate,
    this.onReviewPayments,
    this.paymentRequested = false,
    this.onDemoTools,
    this.canManageBill = false,
    this.branchName,
    this.staffName,
    this.payments,
    this.splitBillEnabled = false,
    super.key,
  });
  final TableDetailRepository repository;
  final SessionBillAmounts Function(TableModel)? amountsBuilder;
  final Widget Function(TableModel)? footerBuilder;
  final Future<void> Function(TableOrderRound)? onViewOrder;
  final bool Function()? canPreviewEstimate;
  final Future<SessionPaymentReview> Function()? onReviewPayments;
  final bool paymentRequested, canManageBill;
  final VoidCallback? onDemoTools;
  final String? branchName, staffName;
  final MainSessionBillRepository? payments;
  final bool splitBillEnabled;

  @override
  State<SessionBillDetailScreen> createState() => _SessionBillDetailState();
}

class _SessionBillDetailState extends State<SessionBillDetailScreen> {
  String? _sessionId;
  bool _previewing = false, _openingOrder = false, _refreshFailed = false;
  bool _reviewing = false;
  SessionPaymentReview? _paymentReview;
  String? _reviewError;
  bool _paying = false, _viewingInvoice = false;
  bool _viewingQr = false;
  bool _initialPaymentHandled = false;
  bool _editingDiscount = false;
  TableModel? _lastTable;
  bool get _closed => widget.payments?.closedConfirmed == true;
  bool get _busy =>
      _editingDiscount ||
      _previewing ||
      _openingOrder ||
      _reviewing ||
      _paying ||
      _viewingInvoice ||
      _viewingQr ||
      widget.payments?.sending == true ||
      widget.payments?.loading == true;
  PaymentMethod _method = PaymentMethod.cash;
  TableModel? get _table => _closed ? _lastTable : widget.repository.table;
  bool get _sameSession =>
      _table != null && _table!.activeSessionId == _sessionId;
  bool get _hasSession =>
      _table?.activeSessionId != null || widget.onDemoTools != null;
  bool get _ready =>
      mounted &&
      _sameSession &&
      _hasSession &&
      !widget.repository.isLoading &&
      widget.repository.loadError == null &&
      !_refreshFailed;
  SessionBillAmounts _amounts(TableModel table) =>
      widget.payments?.bill?.amounts ??
      widget.amountsBuilder?.call(table) ??
      const SessionBillAmounts();

  Future<void> _refresh() async {
    try {
      final before = widget.repository.table;
      if (before?.activeSessionId == _sessionId) _lastTable = before;
      await widget.repository.refresh();
      await widget.payments?.refresh();
      if (mounted && _refreshFailed) setState(() => _refreshFailed = false);
      _openRequestedPayment();
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (_) {
      if (mounted) setState(() => _refreshFailed = true);
    }
  }

  Future<void> _reviewDiscount() async {
    final payments = widget.payments;
    if (_busy || payments == null || !widget.canManageBill) return;
    setState(() => _editingDiscount = true);
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => MainSessionDiscountScreen(
            repository: payments.operations.sessionDiscount(
              payments.sessionId,
              payments.branchId,
            ),
          ),
        ),
      );
      if (mounted) await _refresh();
    } finally {
      if (mounted) setState(() => _editingDiscount = false);
    }
  }

  void _openRequestedPayment() {
    if (!mounted || _initialPaymentHandled || !widget.paymentRequested) return;
    _initialPaymentHandled = true;
    final bill = widget.payments?.bill;
    if (!_ready || !widget.canManageBill || bill == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (bill.pending && bill.payment?.method == 'QR') {
        _viewQr();
      } else if (bill.canCollect) {
        _pay();
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _sessionId = widget.repository.table?.activeSessionId;
    _lastTable = widget.repository.table;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  void _showFailure(Object error) {
    if (!mounted) return;
    if (error is SessionExpiredException) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is AuthenticationException
              ? error.message
              : 'Chưa xác minh được kết quả. Không thu tiền lại; hãy kiểm tra trạng thái.',
        ),
      ),
    );
  }

  Future<void> _pay({bool retry = false}) async {
    final payments = widget.payments;
    if (payments == null || _busy || !_ready || !widget.canManageBill) return;
    setState(() => _paying = true);
    try {
      if (retry) {
        await payments.retryUncertain();
      } else {
        await _refresh();
        if (!mounted ||
            !_ready ||
            payments.bill?.canCollect != true ||
            payments.bill?.matchesRounds(_table!) != true) {
          return;
        }
        final bill = payments.bill!;
        final transfer = await payments.transferQr(tableCode: _table!.code);
        if (!mounted) return;
        final choice = await Navigator.push<PaymentSelection>(
          context,
          MaterialPageRoute(
            builder: (_) => BillPaymentScreen(
              amount: bill.total,
              title: 'Bàn ${_table!.code}',
              reference: 'Phiên: ${shortId(payments.sessionId)}',
              initialMethod: _method,
              qrAvailable: bill.qrAvailable,
              transferAvailable: transfer != null,
              testProvider: bill.qrIsTest,
              statusLabel: bill.label,
              precheck: () async {
                if (!await ensureCashPrecheck(
                      context,
                      payments.operations,
                      payments.branchId,
                    ) ||
                    !mounted) {
                  return false;
                }
                await _refresh();
                return _ready &&
                    payments.bill?.canCollect == true &&
                    payments.bill?.fingerprint == bill.fingerprint &&
                    payments.bill?.matchesRounds(_table!) == true;
              },
            ),
          ),
        );
        if (!mounted ||
            choice == null ||
            !_ready ||
            payments.bill?.fingerprint != bill.fingerprint) {
          return;
        }
        if (choice.method == PaymentMethod.cash) {
          final received = choice.cashReceived;
          if (received != null) await payments.collectCash(received, true);
        } else if (choice.method == PaymentMethod.transfer) {
          final received = choice.cashReceived;
          if (received != null) await payments.confirmTransfer(received, true);
        } else {
          await payments.createQr();
        }
      }
      if (mounted && payments.bill?.payment?.method == 'QR') await _viewQr();
    } catch (error) {
      _showFailure(error);
    } finally {
      if (mounted) {
        await _refresh();
        if (mounted) setState(() => _paying = false);
      }
    }
  }

  Future<void> _viewQr() async {
    final payments = widget.payments;
    if (_viewingQr || payments == null || !widget.canManageBill) return;
    setState(() => _viewingQr = true);
    try {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => SessionQrPaymentScreen(repository: payments),
        ),
      );
      if (mounted) await _refresh();
    } finally {
      if (mounted) setState(() => _viewingQr = false);
    }
  }

  Future<void> _invoice() async {
    if (_busy || widget.payments == null || !widget.canManageBill) return;
    setState(() => _viewingInvoice = true);
    try {
      final invoice = await widget.payments!.invoice();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: .92,
          child: SessionPaidInvoicePreview(
            bill: invoice,
            cashierName: widget.payments!.cashierName,
            table: _table,
            reloadBill: widget.payments!.invoice,
            loadStore: () => loadReceiptStore(
              widget.payments!.operations.identity,
              widget.payments!.branchId,
            ),
          ),
        ),
      );
    } catch (error) {
      _showFailure(error);
    } finally {
      if (mounted) setState(() => _viewingInvoice = false);
    }
  }

  Future<void> _history() async {
    if (_busy || widget.payments == null || !widget.canManageBill) return;
    setState(() => _reviewing = true);
    try {
      final history = await widget.payments!.history();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: .85,
          child: SessionBillHistoryView(history: history),
        ),
      );
    } catch (error) {
      _showFailure(error);
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  Future<void> _closeBillSession() async {
    if (_busy || widget.payments == null || !widget.canManageBill) return;
    setState(() => _paying = true);
    try {
      final confirm = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Đóng phiên bàn?'),
          content: const Text(
            'Hệ thống sẽ kiểm tra hóa đơn, giao dịch và phục vụ. Thao tác này không thu thêm tiền.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Quay lại'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Đóng phiên'),
            ),
          ],
        ),
      );
      if (confirm != true || !mounted) return;
      await widget.payments!.close();
    } catch (error) {
      _showFailure(error);
    } finally {
      if (mounted) {
        await _refresh();
        if (mounted) setState(() => _paying = false);
      }
    }
  }

  Future<void> _openOrder(TableOrderRound order) async {
    if (!_ready || _busy) return;
    setState(() => _openingOrder = true);
    try {
      await _refresh();
      if (!mounted || !_ready) return;
      final current = _table!.orders
          .where((candidate) => candidate.code == order.code)
          .firstOrNull;
      if (current == null) return;
      if (widget.onViewOrder != null) {
        await widget.onViewOrder!(current);
      } else {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => OrderDetailSheet(
            roundNumber: _table!.orders.indexOf(current) + 1,
            order: current,
            history: const [],
            backendReadOnly: true,
          ),
        );
      }
      if (mounted) await _refresh();
    } finally {
      if (mounted) setState(() => _openingOrder = false);
    }
  }

  Future<void> _preview() async {
    if (!_ready || !widget.canManageBill || _busy) return;
    setState(() => _previewing = true);
    try {
      await _refresh();
      if (!mounted ||
          !_ready ||
          widget.payments?.bill?.paid == true ||
          !(widget.canPreviewEstimate?.call() ?? false)) {
        return;
      }
      final table = _table!;
      final amounts = _amounts(table);
      final lines = List<SessionBillLine>.unmodifiable(
        widget.payments?.bill?.displayLines(table) ?? sessionBillLines(table),
      );
      if (amounts.total == null || lines.isEmpty) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: .92,
          child: SessionBillEstimatePreview(
            table: table,
            amounts: amounts,
            lines: lines,
            preparedAt: DateTime.now(),
            branchName: widget.branchName,
            staffName: widget.staffName,
            onCreateQr: _canCreateQrFromPreview ? _createQrFromPreview : null,
            reloadDocument: () async {
              await _refresh();
              if (!_ready ||
                  widget.payments?.bill?.paid == true ||
                  !(widget.canPreviewEstimate?.call() ?? false)) {
                throw const AuthenticationException(
                  'Phiên đã thay đổi. Vui lòng tải lại hóa đơn.',
                );
              }
              final current = _table!;
              final backend = widget.payments;
              final transferQr = await backend?.transferQr(
                tableCode: current.code,
              );
              final store = backend == null
                  ? null
                  : await loadReceiptStore(
                      backend.operations.identity,
                      backend.branchId,
                    );
              return SessionEstimateDocument(
                table: current,
                lines:
                    backend?.bill?.displayLines(current) ??
                    sessionBillLines(current),
                amounts: _amounts(current),
                transferQrPayload: transferQr?.payload,
                transferQrContent: transferQr?.content,
                preparedAt: DateTime.now(),
                branchName: widget.branchName,
                staffName: widget.staffName,
                store: store,
                demo: widget.onDemoTools != null,
                bankQrPayload: backend?.bill?.payment?.verifiedBankQr,
                bankQrExpiresAt: backend?.bill?.payment?.expiresAt,
              );
            },
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  bool get _canCreateQrFromPreview {
    final backend = widget.payments;
    final bill = backend?.bill;
    return backend != null &&
        bill != null &&
        bill.canCollect &&
        bill.qrAvailable &&
        bill.effectiveQrProvider == 'PayOS' &&
        backend.operations.identity.user?.canOperateCounter == true;
  }

  Future<void> _createQrFromPreview() async {
    await widget.payments!.createQr();
    await _refresh();
  }

  Future<void> _reviewPayments() async {
    if (!_ready ||
        _busy ||
        !widget.canManageBill ||
        widget.onReviewPayments == null) {
      return;
    }
    setState(() {
      _reviewing = true;
      _reviewError = null;
      _paymentReview = null;
    });
    try {
      final review = await widget.onReviewPayments!();
      if (!mounted) return;
      if (!_sameSession || !review.matches(_table!)) {
        setState(
          () => _reviewError =
              'Phiên hoặc các lượt gọi món đã thay đổi. Vui lòng kiểm tra lại.',
        );
      } else {
        setState(() => _paymentReview = review);
      }
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _reviewError = error is AuthenticationException
              ? error.message
              : 'Chưa đọc được trạng thái giao dịch. Vui lòng thử lại.',
        );
      }
    } finally {
      if (mounted) setState(() => _reviewing = false);
    }
  }

  @override
  Widget build(BuildContext context) => OperationalRefreshScope(
    enabled: () => !_busy && !widget.repository.isLoading,
    onRefresh: _refresh,
    child: AnimatedBuilder(
      animation: Listenable.merge([
        widget.repository,
        if (widget.payments != null) widget.payments!,
      ]),
      builder: (_, _) {
        final table = _table;
        final showContent = table != null && _sameSession && _hasSession;
        final canPreview =
            _ready &&
            widget.payments?.bill?.paid != true &&
            !_busy &&
            (widget.canPreviewEstimate?.call() ?? false) &&
            _amounts(table!).total != null &&
            sessionBillLines(table).isNotEmpty;
        return Scaffold(
          appBar: BillPageHeader(
            title: 'Chi tiết hóa đơn',
            actions: [
              if (widget.splitBillEnabled &&
                  widget.payments != null &&
                  widget.canManageBill)
                IconButton(
                  tooltip: 'Tách Bill / nhóm thanh toán',
                  icon: const Icon(Icons.call_split),
                  onPressed: _busy || widget.payments!.bill == null
                      ? null
                      : () async {
                          final p = widget.payments!;
                          await Navigator.push<void>(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MainSplitBillScreen(
                                repository: MainSplitBillRepository(
                                  p.operations.identity,
                                  p.bill!.id,
                                  p.sessionId,
                                  p.branchId,
                                ),
                              ),
                            ),
                          );
                          if (mounted) await _refresh();
                        },
                ),
              if (widget.payments != null && widget.canManageBill)
                IconButton(
                  tooltip: 'Lịch sử thanh toán',
                  onPressed: _busy ? null : _history,
                  icon: const Icon(Icons.history),
                ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (widget.repository.isLoading)
                  const LinearProgressIndicator(),
                if (!_sameSession)
                  const Text(
                    'Phiên bàn đã thay đổi hoặc không còn khả dụng. Quay lại để kiểm tra.',
                  ),
                if (_sameSession && !_hasSession)
                  const Text('Bàn chưa có phiên đang hoạt động.'),
                if (_sameSession &&
                    _hasSession &&
                    widget.payments != null &&
                    widget.canManageBill)
                  NoChargeCloseCard(
                    payments: widget.payments!,
                    onClosed: () {
                      _refresh();
                    },
                  ),
                if (_refreshFailed || widget.repository.loadError != null) ...[
                  const Text('Chưa tải được hóa đơn mới nhất.'),
                  TextButton(
                    onPressed: widget.repository.isLoading ? null : _refresh,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (showContent)
                  SessionBillContent(
                    paid: widget.payments?.bill?.paid == true,
                    table: table,
                    amounts: _amounts(table),
                    billLines: widget.payments?.bill?.displayLines(table),
                    paymentStatusLabel: widget.payments?.bill?.label,
                    backendMessage: widget.payments?.bill == null
                        ? null
                        : _closed
                        ? 'Hệ thống đã xác nhận đóng phiên. Có thể xem lại hóa đơn đã thanh toán.'
                        : widget.payments?.bill?.matchesRounds(table) == false
                        ? 'Danh sách đơn đang đồng bộ. Vui lòng tải lại trước khi thu tiền.'
                        : 'Hóa đơn tổng hợp từ hệ thống. Thanh toán và hoàn tất phục vụ là hai bước độc lập.',
                    canManageBill: widget.canManageBill,
                    showPaymentMethods: widget.payments == null,
                    isDemo: widget.onDemoTools != null,
                    method: _method,
                    qrAvailable: widget.payments?.bill?.qrAvailable == true,
                    onMethodChanged:
                        _ready &&
                            !_busy &&
                            !_closed &&
                            widget.payments?.bill?.paid != true
                        ? (method) => setState(() => _method = method)
                        : null,
                    onOpenOrder: _ready && !_busy && !_closed
                        ? _openOrder
                        : null,
                    paymentReview:
                        widget.canManageBill && widget.onReviewPayments != null
                        ? SessionPaymentReviewPanel(
                            review: _paymentReview,
                            stale:
                                _paymentReview != null &&
                                !_paymentReview!.matches(table),
                            busy: _reviewing,
                            error: _reviewError,
                            onCheck: _ready && !_busy && !_closed
                                ? _reviewPayments
                                : null,
                          )
                        : null,
                    footer: widget.payments != null && widget.canManageBill
                        ? Column(
                            children: [
                              SessionBillBackendPanel(
                                repository: widget.payments!,
                                onReviewDiscount:
                                    !_busy && _ready && widget.canManageBill
                                    ? _reviewDiscount
                                    : null,
                                onViewQr:
                                    !_busy &&
                                        widget
                                                .payments!
                                                .bill
                                                ?.payment
                                                ?.method ==
                                            'QR'
                                    ? _viewQr
                                    : null,
                                onRefresh: !_busy ? _refresh : null,
                                onRetry: !_busy && _ready
                                    ? () => _pay(retry: true)
                                    : null,
                                onClose:
                                    !_busy &&
                                        !_closed &&
                                        widget.payments!.canClose
                                    ? _closeBillSession
                                    : null,
                              ),
                            ],
                          )
                        : widget.footerBuilder?.call(table),
                    onDemoTools: _ready ? widget.onDemoTools : null,
                  ),
              ],
            ),
          ),
          bottomNavigationBar: showContent && widget.canManageBill
              ? SessionBillActionBar(
                  paid: widget.payments?.bill?.paid == true,
                  onEstimatePreview: canPreview ? _preview : null,
                  onInvoice: !_busy && widget.payments?.bill?.paid == true
                      ? _invoice
                      : null,
                  onPay:
                      _ready &&
                          !_busy &&
                          widget.payments?.hasUncertainRequest == false &&
                          widget.payments?.bill?.canCollect == true &&
                          widget.payments?.bill?.matchesRounds(table) == true &&
                          (_method == PaymentMethod.cash ||
                              widget.payments?.bill?.qrAvailable == true)
                      ? _pay
                      : null,
                )
              : null,
        );
      },
    ),
  );
}
