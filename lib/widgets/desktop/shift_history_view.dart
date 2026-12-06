import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import 'desktop_state_views.dart';
import 'shift_detail_panel.dart';
import 'shifts_table.dart';
import 'shifts_toolbar.dart';

/// "Lịch sử ca": the shifts of the branch as a table with the chosen one beside it (or instead of the table in a narrow window): its
/// cash, the difference when it was counted and its confirmed transactions. Reads only.
class ShiftHistoryView extends StatelessWidget {
  const ShiftHistoryView({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final s = controller.shifts;
    if (s.loading && s.shifts.isEmpty && s.error == null) {
      return const DesktopMessageView(
        icon: Icons.hourglass_empty,
        title: 'Đang tải ca thu ngân…',
        busy: true,
      );
    }
    if (s.error != null && s.shifts.isEmpty) {
      return DesktopMessageView(
        icon: Icons.cloud_off_outlined,
        title: 'Chưa tải được ca thu ngân',
        message: s.error,
        actionLabel: 'Thử lại',
        onAction: s.load,
      );
    }
    final size = DesktopSize.of(context);
    final compact = size == DesktopSize.compact;
    final table = DesktopPanel(
      child: ShiftsTable(
        shifts: s.shown,
        selectedId: s.selectedId,
        onSelect: s.select,
        atLimit: s.shifts.length >= 100,
        emptyText: s.search.trim().isEmpty
            ? 'Chưa có ca nào.'
            : 'Không có ca nào khớp.',
      ),
    );
    final detail = DesktopPanel(
      child: ShiftDetailPanel(
        shifts: s,
        onBack: compact ? () => s.select(null) : null,
      ),
    );
    final top = [
      if (s.error != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: DesktopBanner(
            message: s.error!,
            isError: true,
            actionLabel: 'Thử lại',
            onAction: s.loading ? null : s.load,
          ),
        ),
      ShiftsToolbar(shifts: s),
    ];
    final content = compact
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: s.selectedId != null ? detail : table,
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                  child: table,
                ),
              ),
              SizedBox(
                width: size == DesktopSize.wide ? 420 : 340,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
                  child: detail,
                ),
              ),
            ],
          );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final head = compact && s.selectedId != null ? const <Widget>[] : top;
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight < 560 * (scale < 1 ? 1.0 : scale)
          // A short window (or big text): the page scrolls instead of squeezing the table out.
          ? ListView(
              children: [
                ...head,
                SizedBox(height: 460, child: content),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...head,
                Expanded(child: content),
              ],
            ),
    );
  }
}
