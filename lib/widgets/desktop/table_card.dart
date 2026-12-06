import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'table_state_style.dart';

/// One table as a coloured card: icon, code, state and what is still due (or the seats). It is the same card on the floor plan and in
/// the grid; the colour is the state of the legend. The selected table gets a thick outline and a tick, a table whose guests asked for the
/// bill gets a badge. The card scales its text down instead of cutting it.
class TableCard extends StatelessWidget {
  const TableCard({required this.controller, required this.table, super.key});
  final DesktopCashierController controller;
  final MainDiningTable table;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final session = c.sessionOf(table);
    final state = c.stateOf(table);
    final selected = c.selectedTableId == table.id;
    final sub = session != null && session.due > 0
        ? formatVnd(session.due)
        : '${table.capacity} chỗ';
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: Semantics(
            button: true,
            selected: selected,
            label: 'Bàn ${table.code}, ${state.label}, $sub',
            excludeSemantics: true,
            child: Material(
              color: state.color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(
                  color: selected ? AppColors.primaryContainer : state.border,
                  width: selected ? 3 : 1.2,
                ),
              ),
              child: InkWell(
                key: Key('cashier-table-${table.code}'),
                borderRadius: BorderRadius.circular(12),
                onTap: () => c.selectTable(table.id),
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(state.icon, size: 22, color: state.onColor),
                          const SizedBox(height: 2),
                          Text(
                            table.code,
                            style: TextStyle(
                              fontFamily: 'SpaceGrotesk',
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: state.onColor,
                            ),
                          ),
                          Text(
                            state.label,
                            style: TextStyle(
                              fontSize: 12,
                              color: state.onColor,
                            ),
                          ),
                          Text(
                            sub,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: session != null && session.due > 0
                                  ? FontWeight.w800
                                  : FontWeight.w400,
                              color: state.onColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (selected)
          Positioned(
            top: -7,
            right: -7,
            child: Container(
              key: Key('table-selected-${table.code}'),
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: AppColors.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.check, size: 14, color: Colors.white),
            ),
          ),
        if (session?.billRequested == true)
          Positioned(
            top: -7,
            left: -7,
            child: Tooltip(
              message: session?.billRequestedLabel == null
                  ? 'Xin bill'
                  : 'Xin bill · ${session!.billRequestedLabel}',
              child: Container(
                key: Key('table-bill-badge-${table.code}'),
                padding: const EdgeInsets.all(3),
                decoration: const BoxDecoration(
                  color: AppColors.secondary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.receipt_long,
                  size: 13,
                  color: Colors.white,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
