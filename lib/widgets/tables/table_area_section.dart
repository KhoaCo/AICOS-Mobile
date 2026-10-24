import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'table_card.dart';

class TableAreaSection extends StatelessWidget {
  const TableAreaSection({
    required this.area,
    required this.tables,
    required this.onTableAction,
    required this.operationalStatusFor,
    super.key,
  });

  final TableArea area;
  final List<TableModel> tables;
  final ValueChanged<TableModel> onTableAction;
  final TableOperationalStatus? Function(TableModel table) operationalStatusFor;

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
                    '${(tables.first.areaName ?? area.label).toUpperCase()} (${area.range})',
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
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: tables.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              mainAxisExtent: 164,
            ),
            itemBuilder: (context, index) {
              final table = tables[index];
              return TableCard(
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
