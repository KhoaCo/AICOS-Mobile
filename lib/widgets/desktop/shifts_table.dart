import 'package:flutter/material.dart';

import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// A money amount the Backend sent as a number, or null.
int? shiftMoney(Object? value) => value is num ? value.toInt() : null;

/// The state of a shift in words and colours: open, closed, or closed/open but waiting for a payment to be reconciled.
(String, Color, Color) shiftChip(JsonObject row) {
  if (row['needsReconciliation'] == true) {
    return ('Cần đối soát', const Color(0xFFFCE8C8), const Color(0xFF7A4A12));
  }
  return row['status'] == 'OPEN'
      ? ('Đang mở', AppColors.tertiaryFixed, AppColors.tertiary)
      : (
          'Đã kết ca',
          AppColors.surfaceContainerHigh,
          AppColors.onSurfaceVariant,
        );
}

/// How far the counted cash was from what was expected, in words ("Khớp", "Thừa 5.000đ", "Thiếu 5.000đ"), or null while the shift is
/// still open (nothing was counted).
String? shiftDifferenceText(JsonObject row) {
  final d = shiftMoney(row['difference']);
  if (d == null) return null;
  if (d == 0) return 'Khớp';
  return d > 0 ? 'Thừa ${formatVnd(d)}' : 'Thiếu ${formatVnd(-d)}';
}

/// The colour of [shiftDifferenceText]: green when it matches, amber for too much, red for too little.
Color shiftDifferenceColor(JsonObject row) {
  final d = shiftMoney(row['difference']);
  if (d == null) return AppColors.onSurfaceVariant;
  if (d == 0) return AppColors.tertiary;
  return d > 0 ? const Color(0xFF7A4A12) : AppColors.error;
}

const _wideTable = 760.0;

/// Column widths shared by the titles and the rows: code · cashier · opened · closed · cash · difference · state, or in a narrow table
/// code (with the cashier under it) · cash (with the difference under it) · state.
List<int> _flexes(bool wide) =>
    wide ? const [3, 3, 3, 3, 3, 3, 3] : const [5, 4, 4];

/// The shifts as a table: titles, one row per shift (the chosen one tinted) and a line saying how many are shown.
class ShiftsTable extends StatelessWidget {
  const ShiftsTable({
    required this.shifts,
    required this.selectedId,
    required this.onSelect,
    required this.emptyText,
    required this.atLimit,
    super.key,
  });
  final List<JsonObject> shifts;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final String emptyText;

  /// The Backend sent as many shifts as it ever sends, so older ones may be missing.
  final bool atLimit;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final wide = box.maxWidth >= _wideTable;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Text(
              'Danh sách ca',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
          ),
          _Titles(wide: wide),
          Expanded(
            child: shifts.isEmpty
                ? Center(
                    child: Text(
                      emptyText,
                      key: const Key('shifts-empty'),
                      style: const TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  )
                : Scrollbar(
                    child: ListView(
                      children: [
                        for (final row in shifts)
                          _Row(
                            row: row,
                            selected: row['id'] == selectedId,
                            wide: wide,
                            onTap: () => onSelect(row['id'] as String),
                          ),
                      ],
                    ),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: Text(
              atLimit
                  ? 'Hiển thị ${shifts.length} ca gần nhất; chọn trạng thái để thu hẹp.'
                  : 'Hiển thị ${shifts.length} ca',
              key: const Key('shifts-count'),
              style: const TextStyle(color: AppColors.onSurfaceVariant),
            ),
          ),
        ],
      );
    },
  );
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
      key: const Key('shifts-titles'),
      color: AppColors.surfaceContainerLow,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: wide
            ? [
                cell(0, 'Mã ca'),
                cell(1, 'Thu ngân'),
                cell(2, 'Mở lúc'),
                cell(3, 'Kết lúc'),
                cell(4, 'Tiền mặt', align: TextAlign.end),
                const SizedBox(width: 12),
                cell(5, 'Chênh lệch'),
                cell(6, 'Trạng thái'),
              ]
            : [
                cell(0, 'Mã ca'),
                cell(1, 'Tiền mặt', align: TextAlign.end),
                const SizedBox(width: 12),
                cell(2, 'Trạng thái'),
              ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.row,
    required this.selected,
    required this.wide,
    required this.onTap,
  });
  final JsonObject row;
  final bool selected, wide;
  final VoidCallback onTap;

  static String _time(Object? iso) {
    final t = DateTime.tryParse(iso?.toString() ?? '');
    return t == null ? '—' : mainTime(t.toLocal());
  }

  @override
  Widget build(BuildContext context) {
    final f = _flexes(wide);
    final (label, background, foreground) = shiftChip(row);
    final cashier = '${row['cashierName'] ?? 'Chưa xác minh tên'}';
    final difference = shiftDifferenceText(row);
    Widget text(String value, {FontWeight? weight, TextAlign? align}) => Text(
      value,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontWeight: weight),
    );
    Widget small(String value, {Color? color, TextAlign? align}) => Text(
      value,
      textAlign: align,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: 11,
        color: color ?? AppColors.outline,
        fontWeight: color == null ? null : FontWeight.w700,
      ),
    );
    final chip = Align(
      alignment: Alignment.centerLeft,
      child: DesktopChip(label, color: background, onColor: foreground),
    );
    final opened = _time(row['openedAtUtc']).split(' ');
    final closed = row['closedAtUtc'] == null
        ? null
        : _time(row['closedAtUtc']).split(' ');
    Widget when(List<String>? parts) => parts == null || parts.length < 2
        ? const Text('—')
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                parts.last,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
              small(parts.first),
            ],
          );
    final cash = formatVnd(shiftMoney(row['cashCollected']));
    return Material(
      color: selected ? AppColors.primaryFixed : Colors.transparent,
      child: InkWell(
        key: Key('shift-row-${row['code']}'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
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
                      child: text('${row['code']}', weight: FontWeight.w800),
                    ),
                    Expanded(flex: f[1], child: text(cashier)),
                    Expanded(flex: f[2], child: when(opened)),
                    Expanded(flex: f[3], child: when(closed)),
                    Expanded(
                      flex: f[4],
                      child: text(
                        cash,
                        weight: FontWeight.w700,
                        align: TextAlign.end,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: f[5],
                      child: difference == null
                          ? const Text('—')
                          : text(difference, weight: FontWeight.w700),
                    ),
                    Expanded(flex: f[6], child: chip),
                  ]
                : [
                    Expanded(
                      flex: f[0],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          text('${row['code']}', weight: FontWeight.w800),
                          small(cashier),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: f[1],
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          text(
                            cash,
                            weight: FontWeight.w700,
                            align: TextAlign.end,
                          ),
                          if (difference != null)
                            small(
                              difference,
                              color: shiftDifferenceColor(row),
                              align: TextAlign.end,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(flex: f[2], child: chip),
                  ],
          ),
        ),
      ),
    );
  }
}
