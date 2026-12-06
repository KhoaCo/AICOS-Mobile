import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/table_state.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'order_group_card.dart';
import 'session_orders_section.dart';
import 'table_action_bar.dart';
import 'table_history_tab.dart';
import 'table_overview_tab.dart';
import 'table_state_style.dart';

/// The selected table, in the order a cashier works: who and since when (header), which view (tabs), what can be done (action bar), then
/// the content of the tab. With enough height the header, tabs and actions stay in view while the content scrolls under them; in a short
/// window or with large text everything scrolls as one block, so the actions never squeeze the content out of the panel.
class TableDetailPanel extends StatelessWidget {
  const TableDetailPanel({required this.controller, this.onBack, super.key});
  final DesktopCashierController controller;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final table = c.selectedTable;
    if (table == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một bàn',
        message: 'Bill và các món của bàn hiện ở đây.',
      );
    }
    final session = c.sessionOf(table);
    // Without a session there is only the overview (nothing to list or to replay).
    final tab = session == null ? TableDetailTab.overview : c.detailTab;
    final header = _Header(
      controller: c,
      table: table,
      session: session,
      onBack: onBack,
    );
    final tabs = session == null
        ? const SizedBox.shrink()
        : _Tabs(controller: c, current: tab);
    final actions = Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: TableActionBar(controller: c, table: table, session: session),
    );
    final hasActions = table.canOrder || session != null;
    final content = switch (tab) {
      TableDetailTab.overview => TableOverviewTab(
        controller: c,
        table: table,
        session: session,
      ),
      TableDetailTab.orders => SessionOrdersSection(
        controller: c,
        table: table,
      ),
      TableDetailTab.history => TableHistoryTab(
        controller: c,
        session: session!,
      ),
    };
    return LayoutBuilder(
      builder: (context, box) {
        final scale = MediaQuery.textScalerOf(context).scale(1);
        final roomy = box.maxHeight >= 560 * (scale < 1 ? 1 : scale);
        if (!roomy) {
          // Everything scrolls as one block (one child, so all of it is built and nothing the cashier needs is missing until it is
          // scrolled to); the buttons follow the content.
          return Scrollbar(
            child: ListView(
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    tabs,
                    Padding(padding: const EdgeInsets.all(16), child: content),
                    if (hasActions) actions,
                  ],
                ),
              ],
            ),
          );
        }
        // The buttons stay at the bottom, never taller than half the panel (they scroll past that); the header, tabs and content scroll
        // above them, so nothing can overflow whatever the text size.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Scrollbar(
                // One child: all of it is built, so nothing is missing until it is scrolled to.
                child: ListView(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header,
                        tabs,
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                          child: content,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (hasActions)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: box.maxHeight * .5),
                child: SingleChildScrollView(child: actions),
              ),
          ],
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.controller,
    required this.table,
    required this.session,
    required this.onBack,
  });
  final DesktopCashierController controller;
  final MainDiningTable table;
  final MainTableSession? session;
  final VoidCallback? onBack;

  /// The time of day when it is today, the date as well when the session was opened on another day.
  String _openedAt(DateTime opened) {
    final now = DateTime.now();
    final today =
        opened.year == now.year &&
        opened.month == now.month &&
        opened.day == now.day;
    return today ? hourMinute(opened) : mainTime(opened);
  }

  @override
  Widget build(BuildContext context) {
    final state = controller.stateOf(table);
    final session = this.session;
    final growth = MediaQuery.textScalerOf(context).scale(1);
    final who = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Bàn ${table.code}',
          key: const Key('table-detail-title'),
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (session != null)
              SessionOpenChip(
                key: const Key('table-detail-session'),
                empty: session.hasNoOrders,
              ),
            TableStateChip(state, key: const Key('table-detail-state')),
            Text(
              '${table.areaName} · ${table.capacity} chỗ',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ],
    );
    Widget times(CrossAxisAlignment align) => Column(
      crossAxisAlignment: align,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Thời gian mở: ${_openedAt(session!.openedAt)}',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        Text(
          'Thời gian sử dụng: ${usageLabel(DateTime.now().difference(session.openedAt))}',
          key: const Key('table-detail-usage'),
          style: const TextStyle(
            fontSize: 12,
            color: AppColors.onSurfaceVariant,
          ),
        ),
      ],
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onBack != null)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                key: const Key('cashier-detail-back'),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back, size: 18),
                label: const Text('Sơ đồ bàn'),
              ),
            ),
          LayoutBuilder(
            builder: (context, box) {
              // The times sit at the right when the panel has room for them beside the table, under it otherwise.
              final beside = session != null && box.maxWidth >= 400 * growth;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.primaryFixed.withValues(alpha: .6),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(state.icon, color: AppColors.primary),
                      ),
                      const SizedBox(width: 12),
                      Expanded(child: who),
                      // Never more than half the panel: a session opened yesterday has a longer time to print.
                      if (beside)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: box.maxWidth * .5,
                          ),
                          child: times(CrossAxisAlignment.end),
                        ),
                    ],
                  ),
                  if (session != null && !beside)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: times(CrossAxisAlignment.start),
                    ),
                ],
              );
            },
          ),
          if (session != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 10,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Còn phải thu: ${formatVnd(session.due)}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  if (session.billRequested)
                    DesktopChip(
                      session.billRequestedLabel == null
                          ? 'Khách xin tính tiền'
                          : 'Khách xin tính tiền · ${session.billRequestedLabel}',
                      color: AppColors.secondaryContainer,
                      onColor: AppColors.onSecondaryContainer,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The three views of a table as one segmented bar: equal widths and the chosen one filled, or wrapped buttons when the bar is too
/// narrow for the three labels (a small panel or large text).
class _Tabs extends StatelessWidget {
  const _Tabs({required this.controller, required this.current});
  final DesktopCashierController controller;
  final TableDetailTab current;

  @override
  Widget build(BuildContext context) {
    final growth = MediaQuery.textScalerOf(context).scale(1);
    // "Chi tiết đơn (2)": how many orders the Bill holds.
    String label(TableDetailTab t) {
      final bill = controller.bill;
      final orders = bill == null
          ? controller.sessionOrders.length
          : OrderGroupCard.group(bill.lines).length;
      return t == TableDetailTab.orders && orders > 0
          ? '${t.label} ($orders)'
          : t.label;
    }

    Widget tab(TableDetailTab t) {
      final selected = t == current;
      return Material(
        color: selected
            ? AppColors.primaryContainer
            : AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          key: Key('cashier-detail-tab-${t.name}'),
          borderRadius: BorderRadius.circular(10),
          onTap: () => controller.setDetailTab(t),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            child: Text(
              label(t),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: selected ? Colors.white : AppColors.onSurface,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: LayoutBuilder(
        builder: (context, box) {
          if (box.maxWidth >= 330 * growth) {
            return Row(
              children: [
                for (final (i, t) in TableDetailTab.values.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: tab(t)),
                ],
              ],
            );
          }
          return Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [for (final t in TableDetailTab.values) tab(t)],
          );
        },
      ),
    );
  }
}
