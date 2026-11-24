import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'order_round_card.dart';

typedef OrderRoundActionCallback =
    void Function(int index, TableOrderRound order, OrderRoundAction action);

class TableOrdersSection extends StatefulWidget {
  const TableOrdersSection({
    required this.table,
    required this.onAction,
    this.readOnly = false,
    this.allowCancellationReview = false,
    this.allowLineCancellation = false,
    this.roundFooterBuilder,
    super.key,
  });

  final TableModel table;
  final OrderRoundActionCallback onAction;
  final bool readOnly;
  final bool allowCancellationReview;
  final bool allowLineCancellation;
  final Widget? Function(TableOrderRound)? roundFooterBuilder;

  @override
  State<TableOrdersSection> createState() => _TableOrdersSectionState();
}

class _TableOrdersSectionState extends State<TableOrdersSection> {
  final Set<String> _collapsed = {};
  final Set<String> _known = {};

  @override
  void initState() {
    super.initState();
    _rememberOrders();
  }

  @override
  void didUpdateWidget(TableOrdersSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    _rememberOrders();
  }

  void _rememberOrders() {
    for (var index = 0; index < widget.table.orders.length; index++) {
      final code = widget.table.orders[index].code;
      if (_known.add(code) && index > 0) _collapsed.add(code);
    }
  }

  TableModel get table => widget.table;
  bool get readOnly => widget.readOnly;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Các lượt gọi món',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
            ),
            _OrderCount(table: table),
          ],
        ),
        const SizedBox(height: 9),
        for (var index = 0; index < table.orders.length; index++) ...[
          if (index > 0) const SizedBox(height: 10),
          OrderRoundCard(
            key: ValueKey(table.orders[index].code),
            index: index,
            order: table.orders[index],
            readOnly: readOnly,
            allowCancellationReview: widget.allowCancellationReview,
            allowLineCancellation: widget.allowLineCancellation,
            expanded: !_collapsed.contains(table.orders[index].code),
            onToggle: () => setState(() {
              final code = table.orders[index].code;
              if (!_collapsed.add(code)) _collapsed.remove(code);
            }),
            footer: widget.roundFooterBuilder?.call(table.orders[index]),
            onAction: (action) =>
                widget.onAction(index, table.orders[index], action),
          ),
        ],
      ],
    );
  }
}

class _OrderCount extends StatelessWidget {
  const _OrderCount({required this.table});

  final TableModel table;

  @override
  Widget build(BuildContext context) {
    final itemCount = table.orders.fold<int>(
      0,
      (sum, order) => sum + order.itemCount,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        '${table.orders.length} lượt · $itemCount món',
        style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w700),
      ),
    );
  }
}
