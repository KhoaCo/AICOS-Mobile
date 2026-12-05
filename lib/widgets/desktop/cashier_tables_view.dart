import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import 'desktop_state_views.dart';
import 'table_detail_panel.dart';
import 'table_map_panel.dart';
import 'tables_header.dart';

/// Sơ đồ bàn: the floor map of the branch beside the detail of the selected table (map, then ~480 px detail on a wide window, ~380 px on a
/// medium one). A narrow window shows one at a time with a way back. The selected table, the area, the map style and the detail tab live in
/// the controller, so a resize keeps them. Nothing here sends an order or a payment by itself.
class CashierTablesView extends StatelessWidget {
  const CashierTablesView({
    required this.controller,
    this.branchName,
    this.trailing,
    super.key,
  });
  final DesktopCashierController controller;

  /// The shift, connection, refresh and bell controls, shown at the right of the page header (null when the window is narrow and shows
  /// them above the page).
  final Widget? trailing;

  /// The branch the cashier is signed in to, shown in the header.
  final String? branchName;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c.tablesLoading && c.areas.isEmpty) {
      return const DesktopMessageView(
        icon: Icons.hourglass_empty,
        title: 'Đang tải sơ đồ bàn…',
        busy: true,
      );
    }
    if (c.tablesError != null && c.areas.isEmpty) {
      return DesktopMessageView(
        icon: Icons.cloud_off_outlined,
        title: 'Chưa tải được sơ đồ bàn',
        message: c.tablesError,
        actionLabel: 'Thử lại',
        onAction: c.loadTables,
      );
    }
    final size = DesktopSize.of(context);
    final map = TableMapPanel(controller: c);
    final detail = DesktopPanel(
      child: TableDetailPanel(
        controller: c,
        onBack: size == DesktopSize.compact ? () => c.selectTable(null) : null,
      ),
    );
    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      child: TablesHeader(
        controller: c,
        branchName: branchName,
        trailing: trailing,
      ),
    );
    Widget body(double side) => Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
            child: map,
          ),
        ),
        SizedBox(
          width: side,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
            child: detail,
          ),
        ),
      ],
    );
    return switch (size) {
      DesktopSize.compact =>
        c.selectedTable != null
            ? Padding(padding: const EdgeInsets.all(12), child: detail)
            : Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                child: TableMapPanel(controller: c, header: header),
              ),
      DesktopSize.medium => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          Expanded(child: body(380)),
        ],
      ),
      // The detail takes about a third of the page, so the totals and the rules note fit side by side on a large window.
      DesktopSize.wide => LayoutBuilder(
        builder: (context, box) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            header,
            Expanded(child: body((box.maxWidth * .34).clamp(480, 580))),
          ],
        ),
      ),
    };
  }
}
