import 'package:flutter/material.dart';

import '../../controllers/cashier_dashboard_controller.dart';
import '../../desktop/desktop_reports_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Under the chart: the busiest hours (or days) and the biggest and smallest transaction, next to the cash of the open shift.
class ReportInsights extends StatelessWidget {
  const ReportInsights({
    required this.reports,
    required this.dashboard,
    super.key,
  });
  final DesktopReportsController reports;
  final CashierDashboardController dashboard;

  @override
  Widget build(BuildContext context) {
    final peaks = ReportPeaks(reports: reports);
    final till = ReportTill(dashboard: dashboard);
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= 620
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: peaks),
                const SizedBox(width: 12),
                Expanded(child: till),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [peaks, const SizedBox(height: 12), till],
            ),
    );
  }
}

/// The three bars that collected most, and the biggest and smallest transaction. Built from the rows the Backend sent, so it says so
/// when the range had more.
class ReportPeaks extends StatelessWidget {
  const ReportPeaks({required this.reports, super.key});
  final DesktopReportsController reports;

  static String _label(ReportBucket b, bool single) {
    if (!single) return b.label;
    final hour = int.parse(b.key);
    return '${b.key}:00 – ${((hour + 1) % 24).toString().padLeft(2, '0')}:00';
  }

  @override
  Widget build(BuildContext context) {
    final single = reports.days == 1;
    final peaks = reports.busiest(3);
    final top = peaks.isEmpty ? 1 : peaks.first.amount;
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              single ? 'Giờ cao điểm' : 'Ngày thu nhiều nhất',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            if (peaks.isEmpty)
              const Text(
                'Chưa có khoản thu trong khoảng này.',
                key: Key('report-peaks-empty'),
                style: TextStyle(color: AppColors.onSurfaceVariant),
              ),
            for (final (i, b) in peaks.indexed)
              Padding(
                key: Key('report-peak-${b.key}'),
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 12,
                      backgroundColor: i == 0
                          ? AppColors.primaryFixed
                          : AppColors.surfaceContainerHigh,
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _label(b, single),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 3),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: b.amount / top,
                              minHeight: 5,
                              color: AppColors.primaryContainer,
                              backgroundColor: AppColors.surfaceContainerHigh,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatVnd(b.amount),
                          style: const TextStyle(
                            fontFamily: 'SpaceGrotesk',
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          '${b.count} giao dịch',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            if (peaks.isNotEmpty) ...[
              const Divider(height: 20),
              _Extreme(
                valueKey: 'report-largest',
                label: 'Giao dịch lớn nhất',
                row: reports.largest,
              ),
              _Extreme(
                valueKey: 'report-smallest',
                label: 'Giao dịch nhỏ nhất',
                row: reports.smallest,
              ),
            ],
            if (reports.partial)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Text(
                  'Tính trên 100 giao dịch gần nhất của khoảng này.',
                  key: Key('report-insights-partial'),
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Extreme extends StatelessWidget {
  const _Extreme({
    required this.valueKey,
    required this.label,
    required this.row,
  });
  final String valueKey, label;
  final JsonObject? row;

  @override
  Widget build(BuildContext context) {
    final r = row;
    if (r == null) return const SizedBox.shrink();
    final paid = DateTime.parse(r['paidAtUtc'] as String).toLocal();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$label · ${hourMinute(paid)} · ${shortTxnRef(r['reference']?.toString())}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            formatVnd(wholeVnd(r['amount'])),
            key: Key(valueKey),
            style: const TextStyle(
              fontFamily: 'SpaceGrotesk',
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

/// The cash of the shift the cashier has open now, as the Backend reports it. It does not follow the range above: a shift is its own
/// period. QR is not in it (it is not in the till).
class ReportTill extends StatelessWidget {
  const ReportTill({required this.dashboard, super.key});
  final CashierDashboardController dashboard;

  @override
  Widget build(BuildContext context) {
    final shift = dashboard.currentShift;
    int? amount(String key) {
      final v = shift?[key];
      return v is num ? v.toInt() : null;
    }

    Widget line(String key, String label, int? value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(
            formatVnd(value),
            key: Key(key),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );
    final opened = DateTime.tryParse('${shift?['openedAtUtc']}')?.toLocal();
    return DesktopPanel(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Két tiền mặt của ca',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
                DesktopChip(
                  shift != null ? 'ĐANG MỞ' : 'CHƯA MỞ CA',
                  color: shift != null
                      ? AppColors.tertiaryFixed
                      : AppColors.secondaryFixed,
                  onColor: shift != null
                      ? AppColors.tertiary
                      : AppColors.onSecondaryContainer,
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (dashboard.shiftError != null)
              Text(
                dashboard.shiftError!,
                key: const Key('report-till-error'),
                style: const TextStyle(color: AppColors.error),
              )
            else if (shift == null)
              const Text(
                'Bạn chưa mở ca nên chưa có số tiền trong két. Mở ca ở Trang chủ trước khi nhận tiền mặt.',
                key: Key('report-till-closed'),
                style: TextStyle(color: AppColors.onSurfaceVariant),
              )
            else ...[
              Text(
                'Dự kiến trong két',
                style: const TextStyle(color: AppColors.onSurfaceVariant),
              ),
              Text(
                formatVnd(amount('expectedCash')),
                key: const Key('report-till-expected'),
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 6),
              line('report-till-opening', 'Tiền đầu ca', amount('openingCash')),
              line(
                'report-till-cash',
                'Tiền mặt đã thu',
                amount('cashCollected'),
              ),
              const SizedBox(height: 4),
              Text(
                'Ca ${shift['code'] ?? ''}${opened == null ? '' : ' · mở lúc ${mainTime(opened)}'}. Số này không đổi theo khoảng ngày đang xem; QR không nằm trong két.',
                key: const Key('report-till-note'),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
