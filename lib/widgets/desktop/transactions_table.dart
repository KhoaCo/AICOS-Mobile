import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'table_pager.dart';

String _two(int n) => n.toString().padLeft(2, '0');

DateTime _paidAt(JsonObject row) =>
    DateTime.parse(row['paidAtUtc'] as String).toLocal();

/// The time of a transaction: hours and minutes for today, with the day before it for an earlier one.
String transactionWhen(JsonObject row, DateTime now) {
  final t = _paidAt(row);
  final today = t.year == now.year && t.month == now.month && t.day == now.day;
  return today
      ? hourMinute(t)
      : '${_two(t.day)}/${_two(t.month)} ${hourMinute(t)}';
}

/// What a collection was for: a table bill or an order, "—" when the Backend does not say.
String transactionKind(JsonObject row) => row['billId'] != null
    ? 'Bill phiên bàn'
    : row['orderId'] != null
    ? 'Đơn hàng'
    : '—';

/// What the Backend says about the state of a collection. It only lists confirmed ones, so this is "Thành công" unless it says otherwise.
String transactionStatus(JsonObject row) =>
    row['status'] == null || row['status'] == 'SUCCEEDED'
    ? 'Thành công'
    : '${row['status']}';

/// The green chip of a state.
Widget transactionStatusChip(JsonObject row, {Key? key}) => DesktopChip(
  transactionStatus(row),
  key: key,
  color: AppColors.tertiaryFixed,
  onColor: AppColors.tertiary,
);

const _wideTable = 700.0;

/// Space between the right-aligned amount and the state that follows it, so the two never touch.
const _amountGap = 24.0;

/// Column widths shared by the titles and the rows: reference · what for · method · time · amount · state, then the "view" button; or in
/// a narrow table time with the reference under it · method · amount.
List<int> _flexes(bool wide) =>
    wide ? const [3, 3, 3, 3, 3, 3] : const [5, 3, 3];

/// The transactions of the page on screen as a table, the open one tinted, with the page buttons at the foot.
class TransactionsTable extends StatelessWidget {
  const TransactionsTable({
    required this.reports,
    required this.emptyText,
    super.key,
  });
  final DesktopReportsController reports;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final r = reports;
    final all = r.searchedRows;
    final rows = r.pageRows;
    final total = all.fold<int>(0, (sum, row) => sum + wholeVnd(row['amount']));
    final first =
        r.page.clamp(0, r.pageCount - 1) * DesktopReportsController.pageSize;
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= _wideTable;
        final now = DateTime.now();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Danh sách giao dịch',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  // Not a flexible child: next to the title's Expanded it would take half the room and sit in the middle.
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: box.maxWidth * .5),
                    child: Text(
                      'Tổng ${formatVnd(total)}',
                      key: const Key('tx-summary'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _Titles(wide: wide),
            Expanded(
              child: all.isEmpty
                  ? Center(
                      child: Text(
                        emptyText,
                        key: const Key('tx-empty'),
                        style: const TextStyle(
                          color: AppColors.onSurfaceVariant,
                        ),
                      ),
                    )
                  : Scrollbar(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final row in rows)
                              _Row(
                                row: row,
                                now: now,
                                wide: wide,
                                selected: row['eventId'] == r.selectedId,
                                onTap: () => r.select(row['eventId'] as String),
                              ),
                          ],
                        ),
                      ),
                    ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      all.isEmpty
                          ? 'Hiển thị 0 giao dịch'
                          : 'Hiển thị ${first + 1}–${first + rows.length} / ${all.length} giao dịch',
                      key: const Key('tx-showing'),
                      style: const TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  ),
                  if (r.pageCount > 1)
                    TablePager(
                      keyPrefix: 'tx',
                      current: r.page.clamp(0, r.pageCount - 1),
                      pageCount: r.pageCount,
                      onPage: r.setPage,
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _Titles extends StatelessWidget {
  const _Titles({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final f = _flexes(wide);
    Widget cell(int i, String text, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: f[i],
          child: Text(
            text,
            textAlign: align,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: AppColors.onSurfaceVariant,
            ),
          ),
        );
    return Container(
      key: const Key('tx-titles'),
      color: AppColors.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: wide
            ? [
                cell(0, 'Mã GD'),
                cell(1, 'Thu cho'),
                cell(2, 'Phương thức'),
                cell(3, 'Thời gian'),
                cell(4, 'Số tiền', align: TextAlign.end),
                const SizedBox(width: _amountGap),
                cell(5, 'Trạng thái'),
                const SizedBox(
                  width: 48,
                  child: Text(
                    'Xem',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.onSurfaceVariant,
                    ),
                  ),
                ),
              ]
            : [
                cell(0, 'Giờ · mã giao dịch'),
                cell(1, 'Phương thức'),
                cell(2, 'Số tiền', align: TextAlign.end),
              ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.row,
    required this.now,
    required this.wide,
    required this.selected,
    required this.onTap,
  });
  final JsonObject row;
  final DateTime now;
  final bool wide, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final f = _flexes(wide);
    final reference = shortTxnRef(row['reference']?.toString());
    final when = transactionWhen(row, now);
    Widget text(String value, {FontWeight? weight, TextAlign? align}) => Text(
      value,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontWeight: weight),
    );
    final amount = text(
      formatVnd(wholeVnd(row['amount'])),
      weight: FontWeight.w800,
      align: TextAlign.end,
    );
    final method = text(ReportMethod.labelOf(row));
    return Material(
      color: selected ? AppColors.primaryFixed : Colors.transparent,
      child: InkWell(
        key: Key('tx-row-${row['eventId']}'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.outlineVariant.withValues(alpha: .5),
              ),
            ),
          ),
          child: Row(
            children: wide
                ? [
                    Expanded(
                      flex: f[0],
                      child: text(reference, weight: FontWeight.w700),
                    ),
                    Expanded(flex: f[1], child: text(transactionKind(row))),
                    Expanded(flex: f[2], child: method),
                    Expanded(flex: f[3], child: text(when)),
                    Expanded(flex: f[4], child: amount),
                    const SizedBox(width: _amountGap),
                    Expanded(
                      flex: f[5],
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: transactionStatusChip(row),
                      ),
                    ),
                    SizedBox(
                      width: 48,
                      child: IconButton(
                        key: Key('tx-view-${row['eventId']}'),
                        tooltip: 'Xem chi tiết',
                        onPressed: onTap,
                        icon: const Icon(Icons.visibility_outlined, size: 20),
                      ),
                    ),
                  ]
                : [
                    Expanded(
                      flex: f[0],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          text(when, weight: FontWeight.w700),
                          Text(
                            reference,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 11,
                              color: AppColors.outline,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(flex: f[1], child: method),
                    Expanded(flex: f[2], child: amount),
                  ],
          ),
        ),
      ),
    );
  }
}
