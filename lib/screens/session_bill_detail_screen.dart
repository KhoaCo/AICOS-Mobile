import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/session_bill_view.dart';
import '../models/table_model.dart';
import '../repositories/table_detail_repository.dart';
import '../widgets/billing/payment_method_sheet.dart' show PaymentMethod;
import '../widgets/billing/session_bill_action_bar.dart';
import '../widgets/billing/session_bill_content.dart';
import '../widgets/billing/session_bill_estimate_preview.dart';
import '../widgets/serving/operational_refresh_scope.dart';
import '../widgets/table_detail/order_detail_sheet.dart';

/// Read-only bill presentation until bill-scoped Payments contracts exist.
/// The parent owns the repository; opening this route never creates a bill.
class SessionBillDetailScreen extends StatefulWidget {
  const SessionBillDetailScreen({
    required this.repository,
    this.amountsBuilder,
    this.footerBuilder,
    this.onViewOrder,
    this.canPreviewEstimate,
    this.paymentRequested = false,
    this.onDemoTools,
    this.canManageBill = false,
    this.branchName,
    this.staffName,
    super.key,
  });
  final TableDetailRepository repository;
  final SessionBillAmounts Function(TableModel)? amountsBuilder;
  final Widget Function(TableModel)? footerBuilder;
  final Future<void> Function(TableOrderRound)? onViewOrder;
  final bool Function()? canPreviewEstimate;
  final bool paymentRequested, canManageBill;
  final VoidCallback? onDemoTools;
  final String? branchName, staffName;

  @override
  State<SessionBillDetailScreen> createState() => _SessionBillDetailState();
}

class _SessionBillDetailState extends State<SessionBillDetailScreen> {
  String? _sessionId;
  bool _previewing = false, _openingOrder = false, _refreshFailed = false;
  PaymentMethod _method = PaymentMethod.cash;
  TableModel? get _table => widget.repository.table;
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
      widget.amountsBuilder?.call(table) ?? const SessionBillAmounts();

  Future<void> _refresh() async {
    try {
      await widget.repository.refresh();
      if (mounted && _refreshFailed) setState(() => _refreshFailed = false);
    } on SessionExpiredException {
      if (mounted) {
        Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
      }
    } catch (_) {
      if (mounted) setState(() => _refreshFailed = true);
    }
  }

  @override
  void initState() {
    super.initState();
    _sessionId = widget.repository.table?.activeSessionId;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _openOrder(TableOrderRound order) async {
    if (!_ready || _openingOrder) return;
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
    if (!_ready || !widget.canManageBill || _previewing) return;
    setState(() => _previewing = true);
    try {
      await _refresh();
      if (!mounted ||
          !_ready ||
          !(widget.canPreviewEstimate?.call() ?? false)) {
        return;
      }
      final table = _table!;
      final amounts = _amounts(table);
      final lines = List<SessionBillLine>.unmodifiable(sessionBillLines(table));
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
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  @override
  Widget build(BuildContext context) => OperationalRefreshScope(
    enabled: () =>
        !_previewing && !_openingOrder && !widget.repository.isLoading,
    onRefresh: _refresh,
    child: AnimatedBuilder(
      animation: widget.repository,
      builder: (_, _) {
        final table = _table;
        final showContent = table != null && _sameSession && _hasSession;
        final canPreview =
            _ready &&
            !_previewing &&
            !_openingOrder &&
            (widget.canPreviewEstimate?.call() ?? false) &&
            _amounts(table!).total != null &&
            sessionBillLines(table).isNotEmpty;
        return Scaffold(
          appBar: AppBar(title: const Text('Hóa đơn phiên bàn')),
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
                if (_refreshFailed || widget.repository.loadError != null) ...[
                  const Text('Chưa tải được hóa đơn mới nhất.'),
                  TextButton(
                    onPressed: widget.repository.isLoading ? null : _refresh,
                    child: const Text('Thử lại'),
                  ),
                ],
                if (showContent)
                  SessionBillContent(
                    table: table,
                    amounts: _amounts(table),
                    canManageBill: widget.canManageBill,
                    isDemo: widget.onDemoTools != null,
                    method: _method,
                    onMethodChanged: _ready
                        ? (method) => setState(() => _method = method)
                        : null,
                    onOpenOrder: _ready && !_openingOrder ? _openOrder : null,
                    footer: widget.footerBuilder?.call(table),
                    onDemoTools: _ready ? widget.onDemoTools : null,
                  ),
              ],
            ),
          ),
          bottomNavigationBar: showContent && widget.canManageBill
              ? SessionBillActionBar(
                  onEstimatePreview: canPreview ? _preview : null,
                )
              : null,
        );
      },
    ),
  );
}
