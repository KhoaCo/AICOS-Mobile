import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_layout.dart';
import '../../desktop/desktop_shifts_controller.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'notification_detail_panel.dart';
import 'notifications_list.dart';

/// The 30 newest staff notifications of the Backend: chips to narrow them (all, unread, or one kind), the list under its days and, beside
/// it (or instead of it in a narrow window), the chosen one in full. Read only: the Backend does not mark them read yet.
class CashierNotificationsView extends StatelessWidget {
  const CashierNotificationsView({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final n = controller.notifications;
    if (n.loading && n.items.isEmpty && n.error == null) {
      return const DesktopMessageView(
        icon: Icons.hourglass_empty,
        title: 'Đang tải thông báo…',
        busy: true,
      );
    }
    if (n.error != null && n.items.isEmpty) {
      return DesktopMessageView(
        icon: Icons.cloud_off_outlined,
        title: 'Chưa tải được thông báo',
        message: n.error,
        actionLabel: 'Thử lại',
        onAction: n.load,
      );
    }
    final size = DesktopSize.of(context);
    final compact = size == DesktopSize.compact;
    final list = DesktopPanel(
      child: NotificationsList(
        days: n.days(DateTime.now()),
        selectedId: n.selectedId,
        onSelect: n.select,
        emptyText: n.items.isEmpty
            ? 'Chưa có thông báo.'
            : 'Không có thông báo nào ở mục này.',
      ),
    );
    final detail = DesktopPanel(
      child: NotificationDetailPanel(
        item: n.selected,
        onBack: compact ? () => n.select(null) : null,
        onOpen: controller.showSection,
      ),
    );
    final chips = Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final f in NoticeFilter.values)
            ChoiceChip(
              key: Key('notices-filter-${f.name}'),
              selected: n.filter == f,
              showCheckmark: false,
              selectedColor: AppColors.primaryContainer,
              backgroundColor: AppColors.surfaceContainerLowest,
              labelStyle: TextStyle(
                fontWeight: FontWeight.w700,
                color: n.filter == f ? Colors.white : AppColors.onSurface,
              ),
              onSelected: (_) => n.setFilter(f),
              label: Text('${f.label} (${n.count(f)})'),
            ),
        ],
      ),
    );
    final banner = n.error == null
        ? const <Widget>[]
        : [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: DesktopBanner(
                message: n.error!,
                isError: true,
                actionLabel: 'Thử lại',
                onAction: n.loading ? null : n.load,
              ),
            ),
          ];
    if (compact) {
      return n.selectedId != null
          ? Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: detail,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...banner,
                chips,
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: list,
                  ),
                ),
              ],
            );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...banner,
        chips,
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                  child: list,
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
          ),
        ),
      ],
    );
  }
}
