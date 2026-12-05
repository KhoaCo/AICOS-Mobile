import 'package:flutter/material.dart';

import '../../desktop/desktop_pos_controller.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';

/// Tables of the branch grouped by area. Selecting one only chooses where the next order goes; it sends and pays nothing.
class PosTablePanel extends StatelessWidget {
  const PosTablePanel({required this.controller, this.onPicked, super.key});

  final DesktopPosController controller;

  /// Called after a table was chosen (a narrow window then moves on to the menu).
  final VoidCallback? onPicked;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller, controller.tables]),
    builder: (context, _) {
      final tables = controller.tables.tables;
      if (tables.isEmpty) {
        return const DesktopMessageView(
          icon: Icons.table_restaurant_outlined,
          title: 'Chưa có bàn',
          message: 'Chi nhánh chưa cấu hình sơ đồ bàn.',
        );
      }
      return Scrollbar(
        child: ListView(
          padding: const EdgeInsets.all(12),
          children: [
            for (final area in TableArea.values) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 6),
                child: Text(
                  area.label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              for (final table in tables.where((t) => t.area == area))
                _TableRow(
                  table: table,
                  selected: controller.tableCode == table.code,
                  onTap: () {
                    controller.selectTable(table);
                    onPicked?.call();
                  },
                ),
            ],
          ],
        ),
      );
    },
  );
}

class _TableRow extends StatelessWidget {
  const _TableRow({
    required this.table,
    required this.selected,
    required this.onTap,
  });
  final TableModel table;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cleaning = table.status == TableStatus.cleaning;
    final occupied = table.status == TableStatus.occupied;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected
            ? AppColors.primaryFixed
            : AppColors.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
          side: BorderSide(
            color: selected
                ? AppColors.primaryContainer
                : AppColors.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          key: Key('pos-table-${table.code}'),
          borderRadius: BorderRadius.circular(10),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Text(
                  table.code,
                  style: const TextStyle(
                    fontFamily: 'SpaceGrotesk',
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DesktopChip(
                        table.status.label,
                        color: cleaning
                            ? AppColors.secondaryFixed
                            : occupied
                            ? AppColors.primaryFixed
                            : AppColors.tertiaryFixed,
                        onColor: cleaning
                            ? AppColors.onSecondaryContainer
                            : occupied
                            ? AppColors.primary
                            : AppColors.tertiary,
                      ),
                      if (table.unpaidAmount > 0)
                        Text(
                          formatVnd(table.unpaidAmount),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  '${table.seatCount} chỗ',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.outline,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
