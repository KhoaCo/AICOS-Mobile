import 'package:flutter/material.dart';

import '../../desktop/desktop_reports_controller.dart';
import '../../theme/app_theme.dart';
import 'report_range_bar.dart';
import 'toolbar_card.dart';

/// Above the transaction table, in one card: the search, the range (a menu of
/// the ready-made ones and the date picker) and a reload, and the payment methods with how many transactions each holds.
class TransactionsToolbar extends StatefulWidget {
  const TransactionsToolbar({required this.reports, super.key});
  final DesktopReportsController reports;

  @override
  State<TransactionsToolbar> createState() => _TransactionsToolbarState();
}

class _TransactionsToolbarState extends State<TransactionsToolbar> {
  // The search keeps its own text controller so typing is not interrupted by rebuilds.
  late final TextEditingController _text = TextEditingController(
    text: widget.reports.search,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Widget _method(ReportMethod method) {
    final r = widget.reports;
    final selected = r.method == method;
    return ChoiceChip(
      key: Key('report-method-${method.name}'),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.primaryContainer,
      backgroundColor: AppColors.surfaceContainerLowest,
      labelStyle: TextStyle(
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppColors.onSurface,
      ),
      onSelected: (_) => r.setMethod(method),
      label: Text('${method.label} (${r.countOf(method)})'),
    );
  }

  /// The range as a drop-down: "Hôm nay", "7 ngày"…, or the dates themselves after the picker.
  Widget _range() {
    final r = widget.reports;
    return PopupMenuButton<ReportPreset?>(
      key: const Key('report-range'),
      enabled: !r.loading,
      tooltip: 'Chọn khoảng ngày',
      onSelected: (preset) =>
          preset == null ? pickReportRange(context, r) : r.usePreset(preset),
      itemBuilder: (_) => [
        for (final preset in ReportPreset.values)
          PopupMenuItem(
            key: Key('report-preset-${preset.name}'),
            value: preset,
            child: Text(
              preset.label,
              style: TextStyle(
                fontWeight: r.preset == preset
                    ? FontWeight.w800
                    : FontWeight.w500,
              ),
            ),
          ),
        const PopupMenuItem(
          key: Key('report-pick'),
          value: null,
          child: Text('Chọn khoảng ngày…'),
        ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          color: AppColors.surfaceContainerLowest,
          border: Border.all(color: AppColors.outlineVariant),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.calendar_month_outlined, size: 18),
            const SizedBox(width: 8),
            Text(
              r.preset?.label ?? r.period.label,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(width: 6),
            const Icon(Icons.keyboard_arrow_down, size: 20),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.reports;
    return ToolbarCard(
      search: TextField(
        key: const Key('tx-search'),
        controller: _text,
        onChanged: r.setSearch,
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.search),
          hintText: 'Tìm mã giao dịch hoặc số tiền',
          suffixIcon: r.search.isEmpty
              ? null
              : IconButton(
                  key: const Key('tx-search-clear'),
                  tooltip: 'Xóa tìm kiếm',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _text.clear();
                    r.setSearch('');
                  },
                ),
        ),
      ),
      actions: [
        _range(),
        IconButton(
          key: const Key('report-refresh'),
          tooltip: 'Tải lại giao dịch',
          onPressed: r.loading ? null : r.load,
          icon: const Icon(Icons.refresh),
        ),
      ],
      chips: [
        for (final method in ReportMethod.values)
          // "Khác" only when something was paid another way, so the usual three buttons stay as they are.
          if (method != ReportMethod.other ||
              r.countOf(method) > 0 ||
              r.method == method)
            _method(method),
      ],
    );
  }
}
