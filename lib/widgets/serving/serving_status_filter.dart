import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class ServingStatusFilter extends StatelessWidget {
  const ServingStatusFilter({
    required this.selected,
    required this.counts,
    required this.onSelected,
    super.key,
  });

  final OrderItemStatus selected;
  final Map<OrderItemStatus, int> counts;
  final ValueChanged<OrderItemStatus> onSelected;

  static const statuses = [
    OrderItemStatus.waiting,
    OrderItemStatus.preparing,
    OrderItemStatus.ready,
    OrderItemStatus.serving,
    OrderItemStatus.served,
  ];

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var index = 0; index < statuses.length; index++) ...[
            if (index > 0) const SizedBox(width: 7),
            ChoiceChip(
              selected: selected == statuses[index],
              onSelected: (_) => onSelected(statuses[index]),
              selectedColor: AppColors.primaryFixed,
              label: Text(
                '${statuses[index].label} (${counts[statuses[index]] ?? 0})',
                style: const TextStyle(fontSize: 11),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
