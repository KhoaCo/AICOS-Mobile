import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../desktop/desktop_shifts_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'table_pager.dart';
import 'transactions_table.dart' show transactionKind, transactionWhen;

const _flexes = [3, 4, 3, 3, 3];

/// "Giao dịch trong ca hiện tại": the confirmed transactions of the shift the cashier has open, six to a page, newest first.
class CurrentShiftTable extends StatelessWidget {
  const CurrentShiftTable({required this.shifts, super.key});
  final DesktopShiftsController shifts;

  @override
  Widget build(BuildContext context) {
    final s = shifts;
    final all = s.mineTransactions;
    final rows = s.minePageRows;
    final current = s.minePage.clamp(0, s.minePageCount - 1);
    final first = current * DesktopShiftsController.minePageSize;
    final now = DateTime.now();
    return LayoutBuilder(
      builder: (context, box) {
        final wide = box.maxWidth >= 560;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Text(
                'Giao dịch trong ca hiện tại',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ),
            if (s.mineLoading && all.isEmpty) const LinearProgressIndicator(),
            _Titles(wide: wide),
            Expanded(
              child: s.mineError != null && all.isEmpty
                  ? Center(
                      child: Text(
                        s.mineError!,
                        key: const Key('shiftcur-error'),
                        style: const TextStyle(color: AppColors.error),
                      ),
                    )
                  : all.isEmpty
                  ? const Center(
                      child: Text(
                        'Chưa có giao dịch nào trong ca này.',
                        key: Key('shiftcur-empty'),
                        style: TextStyle(color: AppColors.onSurfaceVariant),
                      ),
                    )
                  : Scrollbar(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (final row in rows)
                              _Row(row: row, now: now, wide: wide),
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
                      key: const Key('shiftcur-showing'),
                      style: const TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  ),
                  if (s.minePageCount > 1)
                    TablePager(
                      keyPrefix: 'shiftcur',
                      current: current,
                      pageCount: s.minePageCount,
                      onPage: s.setMinePage,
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
    Widget cell(int i, String text, {TextAlign align = TextAlign.start}) =>
        Expanded(
          flex: _flexes[i],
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
      key: const Key('shiftcur-titles'),
      color: AppColors.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: [
          cell(0, wide ? 'Mã GD' : 'Mã GD · giờ'),
          if (wide) cell(1, 'Hóa đơn / Bàn'),
          cell(2, 'Phương thức'),
          if (wide) cell(3, 'Thời gian'),
          cell(4, 'Số tiền', align: TextAlign.end),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.row, required this.now, required this.wide});
  final JsonObject row;
  final DateTime now;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    Widget text(String value, {FontWeight? weight, TextAlign? align}) => Text(
      value,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontWeight: weight),
    );
    final reference = shortTxnRef(row['reference']?.toString());
    final when = transactionWhen(row, now);
    return Container(
      key: Key('shiftcur-row-${row['eventId']}'),
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: AppColors.outlineVariant.withValues(alpha: .5),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            flex: _flexes[0],
            child: wide
                ? text(reference, weight: FontWeight.w700)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      text(reference, weight: FontWeight.w700),
                      Text(
                        when,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.outline,
                        ),
                      ),
                    ],
                  ),
          ),
          if (wide)
            Expanded(flex: _flexes[1], child: text(transactionKind(row))),
          Expanded(flex: _flexes[2], child: text(ReportMethod.labelOf(row))),
          if (wide) Expanded(flex: _flexes[3], child: text(when)),
          Expanded(
            flex: _flexes[4],
            child: text(
              formatVnd(wholeVnd(row['amount'])),
              weight: FontWeight.w800,
              align: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}
