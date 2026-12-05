import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// The figures of the whole range as the Backend counted them: what was collected, in cash, by QR (and any other way), and how many
/// transactions. They do not depend on the 100 rows the list shows.
class ReportKpis extends StatelessWidget {
  const ReportKpis({required this.reports, super.key});
  final DesktopReportsController reports;

  @override
  Widget build(BuildContext context) {
    final d = reports.data!;
    final change = reports.changePercent;
    final average = d.count > 0 ? d.total ~/ d.count : null;
    final cards = <_KpiData>[
      _KpiData(
        'report-total',
        'Tổng thu đã xác nhận',
        formatVnd(d.total),
        Icons.pie_chart_outline,
        change: change,
        since: reports.days == 1 ? 'so với hôm qua' : 'so với kỳ trước',
      ),
      _KpiData(
        'report-cash',
        'Thu tiền mặt',
        formatVnd(d.cash),
        Icons.account_balance_wallet_outlined,
        line: '${reports.percentOf(d.cash)}% • Tính vào két',
      ),
      _KpiData(
        'report-qr',
        'Thu QR',
        formatVnd(d.qr),
        Icons.qr_code_2,
        line: '${reports.percentOf(d.qr)}% • Không cộng két',
      ),
      if (d.other > 0)
        _KpiData(
          'report-other',
          'Thu cách khác',
          formatVnd(d.other),
          Icons.more_horiz,
          line: '${reports.percentOf(d.other)}% • Không cộng két',
        ),
      _KpiData(
        'report-count',
        'Giao dịch đã thu',
        '${d.count}',
        Icons.receipt_long_outlined,
        average: average == null
            ? null
            : 'TB: ${formatVnd(average)} / giao dịch',
      ),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final columns = box.maxWidth >= 900
            ? cards.length
            : box.maxWidth >= 520
            ? 2
            : 1;
        final width = (box.maxWidth - 12 * (columns - 1)) / columns;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final card in cards) SizedBox(width: width, child: _Kpi(card)),
          ],
        );
      },
    );
  }
}

class _KpiData {
  const _KpiData(
    this.valueKey,
    this.label,
    this.value,
    this.icon, {
    this.line,
    this.change,
    this.since,
    this.average,
  });
  final String valueKey, label, value;
  final IconData icon;

  /// The small line under the value; [change] and [average] have their own.
  final String? line, since, average;
  final int? change;
}

class _Kpi extends StatelessWidget {
  const _Kpi(this.data);
  final _KpiData data;

  @override
  Widget build(BuildContext context) {
    final change = data.change;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.primaryFixed.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(data.icon, color: AppColors.primary, size: 28),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    data.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 14),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      data.value,
                      key: Key(data.valueKey),
                      style: const TextStyle(
                        fontFamily: 'SpaceGrotesk',
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (data.line != null) _small(data.line!),
                  if (data.average != null)
                    _small(data.average!, key: const Key('report-average')),
                  if (change != null)
                    Row(
                      children: [
                        if (change != 0)
                          Icon(
                            change > 0
                                ? Icons.arrow_drop_up
                                : Icons.arrow_drop_down,
                            size: 20,
                            color: change > 0
                                ? AppColors.tertiary
                                : AppColors.error,
                          ),
                        Flexible(
                          child: Text(
                            '${change > 0 ? '+' : ''}$change% ${data.since}',
                            key: const Key('report-change'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: change > 0
                                  ? AppColors.tertiary
                                  : change < 0
                                  ? AppColors.error
                                  : AppColors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _small(String text, {Key? key}) => Text(
    text,
    key: key,
    maxLines: 2,
    overflow: TextOverflow.ellipsis,
    style: const TextStyle(fontSize: 13, color: AppColors.onSurfaceVariant),
  );
}
