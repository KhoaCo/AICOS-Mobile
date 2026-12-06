import 'package:flutter/material.dart';

import '../../desktop/desktop_orders_controller.dart';
import '../../desktop/desktop_work_board_controller.dart';
import '../../desktop/work_orders.dart';
import '../../theme/app_theme.dart';
import 'toolbar_card.dart';

/// The width from which the toolbar fits on one line.
const _oneRow = 1040.0;

/// Above the order table: the search, a chip per [WorkFilter] with how many orders it holds, the day and a reload; on one line when there
/// is room, in one card of two lines when not.
class WorkOrdersToolbar extends StatefulWidget {
  const WorkOrdersToolbar({required this.board, super.key});
  final DesktopWorkBoardController board;

  @override
  State<WorkOrdersToolbar> createState() => _WorkOrdersToolbarState();
}

class _WorkOrdersToolbarState extends State<WorkOrdersToolbar> {
  // The search keeps its own text controller so typing is not interrupted by rebuilds.
  late final TextEditingController _text = TextEditingController(
    text: widget.board.source.search,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Widget _chip(WorkFilter filter) {
    final b = widget.board;
    final selected = b.filter == filter;
    return ChoiceChip(
      key: Key('work-filter-${filter.name}'),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.primaryContainer,
      backgroundColor: AppColors.surfaceContainerLowest,
      visualDensity: VisualDensity.compact,
      labelPadding: const EdgeInsets.symmetric(horizontal: 2),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : AppColors.onSurface,
      ),
      onSelected: (_) => b.setFilter(filter),
      label: Text('${filter.label} (${b.countOf(filter)})'),
    );
  }

  Widget _day() {
    final b = widget.board;
    return PopupMenuButton<OrdersDay>(
      key: const Key('work-day'),
      tooltip: 'Chọn ngày',
      onSelected: b.setDay,
      itemBuilder: (_) => [
        for (final d in OrdersDay.values)
          PopupMenuItem(
            key: Key('work-day-${d.name}'),
            value: d,
            child: Text(
              d.label,
              style: TextStyle(
                fontWeight: b.source.day == d
                    ? FontWeight.w800
                    : FontWeight.w500,
              ),
            ),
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
            Text(
              b.source.day.label,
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
    final b = widget.board;
    final source = b.source;
    final search = TextField(
      key: const Key('work-search'),
      controller: _text,
      onChanged: b.setSearch,
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: AppColors.surfaceContainerLowest,
        border: const OutlineInputBorder(),
        prefixIcon: const Icon(Icons.search),
        hintText: 'Tìm mã đơn, bàn, tên món...',
        suffixIcon: source.search.isEmpty
            ? null
            : IconButton(
                key: const Key('work-search-clear'),
                tooltip: 'Xóa tìm kiếm',
                icon: const Icon(Icons.close),
                onPressed: () {
                  _text.clear();
                  b.setSearch('');
                },
              ),
      ),
    );
    final refresh = IconButton(
      key: const Key('work-refresh'),
      tooltip: 'Tải lại đơn hàng',
      onPressed: source.loading ? null : source.load,
      icon: const Icon(Icons.refresh),
    );
    final chips = [for (final filter in WorkFilter.values) _chip(filter)];
    return LayoutBuilder(
      builder: (context, box) => box.maxWidth >= _oneRow
          // Room for everything on one line, as in the design: the search, the states, then the day at the right (the header has the reload).
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Row(
                children: [
                  SizedBox(width: 200, child: search),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Wrap(spacing: 8, runSpacing: 8, children: chips),
                  ),
                  const SizedBox(width: 12),
                  _day(),
                ],
              ),
            )
          // Otherwise a card: the search, the day and the reload on the first line, the states under them.
          : ToolbarCard(
              search: search,
              actions: [_day(), refresh],
              chips: chips,
            ),
    );
  }
}
