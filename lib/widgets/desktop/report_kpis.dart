import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'kpi_card.dart';

/// The figures of the whole range as the Backend counted them: what was collected, in cash, by QR (and any other way), and how many
/// transactions. They do not depend on the 100 rows the list shows. The same card as Sơ đồ bàn and Ca thu ngân, as tall as each other.
class ReportKpis extends StatelessWidget {
  const ReportKpis({required this.reports, super.key});
  final DesktopReportsController reports;

  /// "+5% so với hôm qua": the change against the last period, green when up and red when down.
  Widget _change(int change, String since) {
    final color = change > 0
        ? AppColors.tertiary
        : change < 0
        ? AppColors.error
        : AppColors.onSurfaceVariant;
    return Row(
      children: [
        if (change != 0)
          Icon(
            change > 0 ? Icons.arrow_drop_up : Icons.arrow_drop_down,
            size: 20,
            color: color,
          ),
        Flexible(
          child: Text(
            '${change > 0 ? '+' : ''}$change% $since',
            key: const Key('report-change'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 13, color: color),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = reports.data!;
    final change = reports.changePercent;
    final average = d.count > 0 ? d.total ~/ d.count : null;
    return KpiWrap(
      cards: [
        KpiCard(
          valueKey: 'report-total',
          label: 'Tổng thu đã xác nhận',
          value: formatVnd(d.total),
          icon: Icons.pie_chart_outline,
          extra: change == null
              ? null
              : _change(
                  change,
                  reports.days == 1 ? 'so với hôm qua' : 'so với kỳ trước',
                ),
        ),
        KpiCard(
          valueKey: 'report-cash',
          label: 'Thu tiền mặt',
          value: formatVnd(d.cash),
          icon: Icons.account_balance_wallet_outlined,
          lines: ['${reports.percentOf(d.cash)}% • Tính vào két'],
        ),
        KpiCard(
          valueKey: 'report-qr',
          label: 'Thu QR',
          value: formatVnd(d.qr),
          icon: Icons.qr_code_2,
          lines: ['${reports.percentOf(d.qr)}% • Không cộng két'],
        ),
        if (d.other > 0)
          KpiCard(
            valueKey: 'report-other',
            label: 'Thu cách khác',
            value: formatVnd(d.other),
            icon: Icons.more_horiz,
            lines: ['${reports.percentOf(d.other)}% • Không cộng két'],
          ),
        KpiCard(
          valueKey: 'report-count',
          label: 'Giao dịch đã thu',
          value: '${d.count}',
          icon: Icons.receipt_long_outlined,
          lines: [if (average != null) 'TB: ${formatVnd(average)} / giao dịch'],
          lineKeys: const {0: Key('report-average')},
        ),
      ],
    );
  }
}
