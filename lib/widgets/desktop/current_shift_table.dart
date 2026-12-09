import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../desktop/desktop_shifts_controller.dart';
import '../../desktop/transaction_owners.dart' show TransactionOwner;
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'table_pager.dart';
import 'transaction_detail_panel.dart';
import 'transactions_table.dart' show transactionKind, transactionWhen;

const _flexes = [3, 4, 3, 3, 3];

/// "Giao dịch trong ca hiện tại": the confirmed transactions of the shift the cashier has open, six to a page, newest first, with a
/// search and the payment methods above them. A row opens the transaction in a dialog ([owner]: this shift and its cashier;
/// [onOpenOrders] goes to the Hóa đơn page).
class CurrentShiftTable extends StatelessWidget {
  const CurrentShiftTable({
    required this.shifts,
    this.owner,
    this.onOpenOrders,
    super.key,
  });
  final DesktopShiftsController shifts;
  final TransactionOwner? owner;
  final VoidCallback? onOpenOrders;

  Future<void> _open(BuildContext context, JsonObject row) async {
    shifts.selectMine('${row['eventId']}');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        key: const Key('shiftcur-detail-dialog'),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460, maxHeight: 560),
          child: Stack(
            children: [
              TransactionDetailPanel(
                row: row,
                owner: owner,
                onOpenOrders: onOpenOrders == null
                    ? null
                    : () {
                        Navigator.pop(dialogContext);
                        onOpenOrders!();
                      },
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  key: const Key('shiftcur-detail-close'),
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.pop(dialogContext),
                  icon: const Icon(Icons.close),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    shifts.selectMine(null);
  }

  @override
  Widget build(BuildContext context) {
    final s = shifts;
    final all = s.mineTransactions;
    final shown = s.mineShown;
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
            if (all.isNotEmpty) _Filters(shifts: s),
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
                  : shown.isEmpty
                  ? const Center(
                      child: Text(
                        'Không có giao dịch khớp.',
                        key: Key('shiftcur-no-match'),
                        style: TextStyle(color: AppColors.onSurfaceVariant),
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
                                selected: row['eventId'] == s.mineSelectedId,
                                onTap: () => _open(context, row),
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
                      shown.isEmpty
                          ? 'Hiển thị 0 giao dịch'
                          : 'Hiển thị ${first + 1}–${first + rows.length} / ${shown.length} giao dịch',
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

/// The search and the payment methods (with how many transactions each holds) above the table.
class _Filters extends StatefulWidget {
  const _Filters({required this.shifts});
  final DesktopShiftsController shifts;

  @override
  State<_Filters> createState() => _FiltersState();
}

class _FiltersState extends State<_Filters> {
  // The search keeps its own text controller so typing is not interrupted by rebuilds.
  late final TextEditingController _text = TextEditingController(
    text: widget.shifts.mineSearch,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.shifts;
    Widget chip(ReportMethod method) {
      final selected = s.mineMethod == method;
      return ChoiceChip(
        key: Key('shiftcur-method-${method.name}'),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.primaryContainer,
        backgroundColor: AppColors.surfaceContainerLowest,
        labelStyle: TextStyle(
          fontWeight: FontWeight.w700,
          color: selected ? Colors.white : AppColors.onSurface,
        ),
        onSelected: (_) => s.setMineMethod(method),
        label: Text('${method.label} (${s.mineCountOf(method)})'),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('shiftcur-search'),
            controller: _text,
            onChanged: s.setMineSearch,
            decoration: InputDecoration(
              isDense: true,
              border: const OutlineInputBorder(),
              prefixIcon: const Icon(Icons.search),
              hintText: 'Tìm mã giao dịch hoặc số tiền',
              suffixIcon: s.mineSearch.isEmpty
                  ? null
                  : IconButton(
                      key: const Key('shiftcur-search-clear'),
                      tooltip: 'Xóa tìm kiếm',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _text.clear();
                        s.setMineSearch('');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final method in ReportMethod.values)
                // "Khác" only when something was paid another way, so the usual three buttons stay as they are.
                if (method != ReportMethod.other ||
                    s.mineCountOf(method) > 0 ||
                    s.mineMethod == method)
                  chip(method),
            ],
          ),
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
  final bool wide;
  final bool selected;
  final VoidCallback onTap;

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
    return Material(
      color: selected ? AppColors.primaryFixed : Colors.transparent,
      child: InkWell(
        key: Key('shiftcur-row-${row['eventId']}'),
        onTap: onTap,
        child: Container(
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
              Expanded(
                flex: _flexes[2],
                child: text(ReportMethod.labelOf(row)),
              ),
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
        ),
      ),
    );
  }
}
