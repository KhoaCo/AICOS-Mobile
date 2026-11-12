import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'compact_table_grid.dart';
import 'table_card.dart';

class TableAreaSection extends StatelessWidget {
  const TableAreaSection({
    required this.area,
    required this.tables,
    required this.onTableAction,
    required this.operationalStatusFor,
    this.showRange = true,
    this.cardBuilder,
    this.hasOperationalBadges = true,
    super.key,
  });

  final TableArea area;
  final List<TableModel> tables;
  final ValueChanged<TableModel> onTableAction;
  final TableOperationalStatus? Function(TableModel table) operationalStatusFor;
  final bool showRange;
  final Widget Function(TableModel)? cardBuilder;
  final bool hasOperationalBadges;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                const CircleAvatar(
                  radius: 4,
                  backgroundColor: AppColors.primary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${(tables.first.areaName ?? area.label).toUpperCase()}${showRange ? ' (${area.range})' : ''}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${tables.length} bàn',
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          CompactTableGrid(
            hasOperationalBadges: hasOperationalBadges,
            itemCount: tables.length,
            itemBuilder: (context, index) {
              final table = tables[index];
              if (cardBuilder != null) return cardBuilder!(table);
              return TableCard(
                compact: true,
                table: table,
                operationalStatus: operationalStatusFor(table),
                onAction: () => onTableAction(table),
              );
            },
          ),
        ],
      ),
    );
  }
}
