import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/table_floor_plan.dart';
import '../../desktop/table_state.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'table_floor_plan_view.dart';
import 'table_state_style.dart';
import 'table_card.dart';

/// The map card of Sơ đồ bàn: the area tabs with the colour legend and the plan/grid switch on one line (wrapping when narrow), then the
/// tables of the area (on the floor plan when the manager placed them, as a grid otherwise). Tables nobody placed are never hidden: they
/// sit under the plan.
class TableMapPanel extends StatelessWidget {
  const TableMapPanel({required this.controller, this.header, super.key});
  final DesktopCashierController controller;

  /// Page header that scrolls with the map (a narrow window has no room to keep it fixed above).
  final Widget? header;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final area = c.activeArea;
    final banner = c.tablesError == null
        ? null
        : DesktopBanner(
            message: c.tablesError!,
            isError: true,
            actionLabel: 'Thử lại',
            onAction: c.tablesLoading ? null : c.loadTables,
          );
    if (area == null) {
      return DesktopPanel(
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            ?banner,
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(
                child: Text(
                  'Chi nhánh chưa cấu hình sơ đồ bàn.',
                  key: Key('tables-empty'),
                  style: TextStyle(color: AppColors.onSurfaceVariant),
                ),
              ),
            ),
          ],
        ),
      );
    }
    final toolbar = _Toolbar(controller: c, active: area);
    final body = _AreaBody(controller: c, area: area);
    return DesktopPanel(
      child: LayoutBuilder(
        builder: (context, box) {
          final scale = MediaQuery.textScalerOf(context).scale(1);
          final roomy =
              header == null && box.maxHeight >= 480 * (scale < 1 ? 1 : scale);
          if (!roomy) {
            // One child: the whole map is built at once, so no table is missing from the tree when a banner pushes it down.
            return Scrollbar(
              child: ListView(
                padding: const EdgeInsets.all(14),
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ?header,
                      ?banner,
                      toolbar,
                      const SizedBox(height: 12),
                      body,
                    ],
                  ),
                ],
              ),
            );
          }
          // The tabs, legend and switch stay in view while the plan scrolls under them.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [?banner, toolbar],
                ),
              ),
              Expanded(
                child: Scrollbar(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(14, 2, 14, 14),
                    children: [body],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// The area tabs, the colour legend and the plan/grid switch.
class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.controller, required this.active});
  final DesktopCashierController controller;
  final MainTableArea active;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final area in controller.areas)
        ChoiceChip(
          key: Key('tables-area-${area.id}'),
          selected: area.id == active.id,
          showCheckmark: false,
          selectedColor: AppColors.primaryContainer,
          backgroundColor: AppColors.surfaceContainerLowest,
          labelStyle: TextStyle(
            fontWeight: FontWeight.w700,
            color: area.id == active.id ? Colors.white : AppColors.onSurface,
          ),
          onSelected: (_) => controller.selectArea(area.id),
          label: Text(area.name),
        ),
      const SizedBox(width: 6),
      // "Ngừng phục vụ" is listed only when a table is out of service, so the usual four colours share the row with the area tabs.
      for (final state in TableState.legend.where(
        (s) =>
            s != TableState.outOfService ||
            controller.tables.any(
              (t) => controller.stateOf(t) == TableState.outOfService,
            ),
      ))
        Row(
          key: Key('tables-legend-${state.name}'),
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: state.color,
                shape: BoxShape.circle,
                border: Border.all(color: state.border),
              ),
            ),
            const SizedBox(width: 5),
            Text(
              state.label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      const SizedBox(width: 6),
      for (final mode in TableMapMode.values)
        ChoiceChip(
          key: Key('tables-mode-${mode.name}'),
          selected: controller.mapMode == mode,
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          selectedColor: AppColors.primaryFixed,
          avatar: Icon(
            mode == TableMapMode.plan
                ? Icons.map_outlined
                : Icons.grid_view_outlined,
            size: 16,
          ),
          onSelected: (_) => controller.setMapMode(mode),
          label: Text(mode.label),
        ),
    ],
  );
}

class _AreaBody extends StatelessWidget {
  const _AreaBody({required this.controller, required this.area});
  final DesktopCashierController controller;
  final MainTableArea area;

  @override
  Widget build(BuildContext context) {
    if (area.tables.isEmpty) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            'Khu này chưa có bàn.',
            key: Key('tables-area-empty'),
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
        ),
      );
    }
    final plan = TableFloorPlan.of(area);
    final drawn = controller.mapMode == TableMapMode.plan && plan.hasPlan;
    final leftover = drawn ? plan.unplaced : area.tables;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controller.mapMode == TableMapMode.plan && !plan.hasPlan)
          const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text(
              'Khu này chưa có vị trí bàn nên hiện dạng lưới.',
              key: Key('tables-no-plan'),
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            ),
          ),
        if (drawn) TableFloorPlanView(controller: controller, plan: plan),
        if (drawn && leftover.isNotEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(2, 14, 2, 8),
            child: Text(
              'Bàn chưa đặt vị trí',
              key: Key('tables-unplaced'),
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ),
        if (leftover.isNotEmpty)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final table in leftover)
                SizedBox(
                  width: 148,
                  height: 118,
                  child: TableCard(controller: controller, table: table),
                ),
            ],
          ),
      ],
    );
  }
}
