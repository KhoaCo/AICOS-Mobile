import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../desktop/desktop_reports_controller.dart';
import 'desktop_state_views.dart';
import 'transaction_detail_panel.dart';
import 'transactions_table.dart';
import 'transactions_toolbar.dart';

/// Lịch sử giao dịch: a card to search and narrow the transactions (method, range), then every confirmed collection of the range as a
/// table, seven to a page, newest first, with the open one beside it (or instead of the table in a narrow window). It reads the same
/// range as the report (the one the cashier chose last), so the two never disagree. Read only: the Backend gives the newest 100
/// transactions of a range, and says so when there are more.
class CashierTransactionsView extends StatelessWidget {
  const CashierTransactionsView({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final r = controller.reports;
    final size = DesktopSize.of(context);
    final compact = size == DesktopSize.compact;
    final table = DesktopPanel(
      child: r.data == null && r.error == null && r.loading
          ? const Center(
              child: Text('Đang tải giao dịch…', key: Key('tx-loading')),
            )
          : r.data == null
          ? const SizedBox.shrink()
          : TransactionsTable(
              reports: r,
              emptyText: r.search.trim().isEmpty && r.method == ReportMethod.all
                  ? 'Chưa có giao dịch trong khoảng này.'
                  : 'Không có giao dịch khớp.',
            ),
    );
    final selected = r.selected;
    final detail = DesktopPanel(
      child: TransactionDetailPanel(
        row: selected,
        owner: controller.owners.of(selected),
        onBack: compact ? () => r.select(null) : null,
        onOpenOrders: () => controller.showSection(CashierSection.orders),
      ),
    );
    final top = [
      TransactionsToolbar(reports: r),
      if (r.rangeMessage != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: DesktopBanner(
            key: const Key('report-range-message'),
            message: r.rangeMessage!,
            isError: true,
            onClose: r.dismissRangeMessage,
          ),
        ),
      if (r.error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: DesktopBanner(
            key: const Key('report-error'),
            message: r.error!,
            isError: true,
            actionLabel: 'Thử lại',
            onAction: r.loading ? null : r.load,
          ),
        ),
      if (r.loading) const LinearProgressIndicator(),
      if (r.partial)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: _PartialNote(reports: r),
        ),
    ];
    final content = compact
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: selected != null ? detail : table,
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                  child: table,
                ),
              ),
              SizedBox(
                width: size == DesktopSize.wide ? 420 : 340,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
                  child: detail,
                ),
              ),
            ],
          );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final head = compact && selected != null ? const <Widget>[] : top;
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight < 560 * (scale < 1 ? 1.0 : scale)
          // A short window (or big text): the page scrolls instead of squeezing the table out (all built at once, so nothing is missing).
          ? SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...head,
                  SizedBox(height: 520, child: content),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...head,
                Expanded(child: content),
              ],
            ),
    );
  }
}

/// The Backend sent the newest 100 of more: say so, and offer the one range that is sure to be shorter.
class _PartialNote extends StatelessWidget {
  const _PartialNote({required this.reports});
  final DesktopReportsController reports;

  @override
  Widget build(BuildContext context) => DesktopBanner(
    key: const Key('tx-partial'),
    message:
        'Khoảng này có ${reports.data!.count} giao dịch, danh sách chỉ hiện 100 giao dịch gần nhất. Chọn khoảng ngắn hơn để xem đủ.',
    actionLabel: reports.days > 1 ? 'Chỉ hôm nay' : null,
    onAction: reports.days > 1 && !reports.loading
        ? () => reports.usePreset(ReportPreset.today)
        : null,
  );
}
