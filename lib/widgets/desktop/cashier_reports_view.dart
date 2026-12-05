import 'package:flutter/material.dart';

import '../../controllers/cashier_dashboard_controller.dart';
import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_reports_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'page_header.dart';
import 'report_charts.dart';
import 'report_insights.dart';
import 'report_kpis.dart';
import 'report_products.dart';
import 'report_range_bar.dart';

/// Báo cáo: the confirmed collections of the branch over a range of days (at most 93): the figures, a chart by hour or day split into
/// cash and QR, the share of each method and the newest transactions. Read only. The numbers are collections the Backend confirmed, not
/// sales: the labels say so. [trailing] are the shift, refresh and notification controls shown in the header.
class CashierReportsView extends StatelessWidget {
  const CashierReportsView({
    required this.controller,
    this.trailing,
    super.key,
  });
  final DesktopCashierController controller;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final r = controller.reports;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DesktopPageHeader(
          title: 'Báo cáo',
          subtitle:
              'Thống kê khoản thu tiền mặt và thanh toán QR của chi nhánh',
          trailing: trailing,
        ),
        Expanded(
          child: Scrollbar(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              // One child: the whole report is built at once, so nothing is missing from the tree when a banner pushes it down.
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ReportRangeBar(reports: r),
                    if (r.rangeMessage != null)
                      DesktopBanner(
                        key: const Key('report-range-message'),
                        message: r.rangeMessage!,
                        isError: true,
                        onClose: r.dismissRangeMessage,
                      ),
                    if (r.error != null)
                      DesktopBanner(
                        key: const Key('report-error'),
                        message: r.error!,
                        isError: true,
                        actionLabel: 'Thử lại',
                        onAction: r.loading ? null : r.load,
                      ),
                    if (r.loading) const LinearProgressIndicator(),
                    const SizedBox(height: 8),
                    if (r.data == null && r.error == null && r.loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 48),
                        child: Center(
                          child: Text(
                            'Đang tải báo cáo…',
                            key: Key('report-loading'),
                            style: TextStyle(color: AppColors.onSurfaceVariant),
                          ),
                        ),
                      )
                    else if (r.data != null) ...[
                      ReportKpis(reports: r),
                      const SizedBox(height: 12),
                      _Body(
                        reports: r,
                        dashboard: controller.dashboard,
                        onAllTransactions: () =>
                            controller.showSection(CashierSection.transactions),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The chart, and beside it (or under it in a narrow window) the share of each method and the newest transactions.
class _Body extends StatelessWidget {
  const _Body({
    required this.reports,
    required this.dashboard,
    required this.onAllTransactions,
  });
  final DesktopReportsController reports;
  final CashierDashboardController dashboard;
  final VoidCallback onAllTransactions;

  @override
  Widget build(BuildContext context) {
    final chart = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RevenueChart(reports: reports),
        if (reports.readSales != null) ...[
          const SizedBox(height: 12),
          ReportProducts(reports: reports),
        ],
        const SizedBox(height: 12),
        ReportInsights(reports: reports, dashboard: dashboard),
      ],
    );
    final side = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PaymentDonut(reports: reports),
        const SizedBox(height: 12),
        _RecentTransactions(reports: reports, onAll: onAllTransactions),
      ],
    );
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 900
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: chart),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: side),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [chart, const SizedBox(height: 12), side],
            ),
    );
  }
}

/// The newest transactions of the range (the full list, with search and detail, is Lịch sử giao dịch).
class _RecentTransactions extends StatelessWidget {
  const _RecentTransactions({required this.reports, required this.onAll});
  final DesktopReportsController reports;
  final VoidCallback onAll;

  static const _shown = 5;

  @override
  Widget build(BuildContext context) {
    final rows = reports.recent(_shown);
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Giao dịch gần đây',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            if (rows.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text(
                    'Không có giao dịch.',
                    key: Key('report-rows-empty'),
                    style: TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                ),
              ),
            for (final row in rows)
              Padding(
                key: Key('report-row-${row['eventId']}'),
                padding: const EdgeInsets.symmetric(vertical: 7),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            mainTime(
                              DateTime.parse(
                                row['paidAtUtc'] as String,
                              ).toLocal(),
                            ),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            shortTxnRef(row['reference']?.toString()),
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    DesktopChip(ReportMethod.labelOf(row)),
                    const SizedBox(width: 10),
                    Text(
                      formatVnd(wholeVnd(row['amount'])),
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('report-all-transactions'),
                onPressed: onAll,
                child: const Text('Xem lịch sử giao dịch'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
