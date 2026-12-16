import 'package:flutter/material.dart';

import '../../desktop/desktop_layout.dart';
import '../../desktop/desktop_shifts_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import 'desktop_state_views.dart';
import 'notification_detail_panel.dart';
import 'notifications_list.dart';
import 'toolbar_card.dart';

/// The 30 newest staff notifications of the Backend, the same page for a Cashier and a Barista: a card to search them and narrow them (all, unread, or one kind), the list six to a
/// page and, beside it (or instead of it in a narrow window), the chosen one in full. Opening one, or the button above, marks it read.
class NotificationsView extends StatelessWidget {
  const NotificationsView({
    required this.notifications,
    required this.actionFor,
    super.key,
  });
  final DesktopNotificationsController notifications;

  /// Where a notification leads (the button at its foot), by role.
  final NoticeAction? Function(JsonObject item) actionFor;

  @override
  Widget build(BuildContext context) {
    final n = notifications;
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
        notifications: n,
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
        actionFor: actionFor,
      ),
    );
    final toolbar = _Toolbar(notifications: n);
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
    if (compact && n.selectedId != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: detail,
      );
    }
    final content = compact
        ? Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: list,
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 12, 12),
                  child: list,
                ),
              ),
              SizedBox(
                width: size == DesktopSize.wide ? 460 : 360,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(0, 0, 16, 12),
                  child: detail,
                ),
              ),
            ],
          );
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return LayoutBuilder(
      builder: (context, box) => box.maxHeight < 560 * (scale < 1 ? 1.0 : scale)
          // A short window (or big text): the page scrolls instead of squeezing the list out (all built at once, so nothing is missing).
          ? SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...banner,
                  toolbar,
                  SizedBox(height: 520, child: content),
                ],
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...banner,
                toolbar,
                Expanded(child: content),
              ],
            ),
    );
  }
}

/// Above the list, in the card every list page has: the search, a reload, and the chips with how many notifications each holds.
class _Toolbar extends StatefulWidget {
  const _Toolbar({required this.notifications});
  final DesktopNotificationsController notifications;

  @override
  State<_Toolbar> createState() => _ToolbarState();
}

class _ToolbarState extends State<_Toolbar> {
  // The search keeps its own text controller so typing is not interrupted by rebuilds.
  late final TextEditingController _text = TextEditingController(
    text: widget.notifications.search,
  );

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.notifications;
    return ToolbarCard(
      search: TextField(
        key: const Key('notices-search'),
        controller: _text,
        onChanged: n.setSearch,
        decoration: InputDecoration(
          isDense: true,
          border: const OutlineInputBorder(),
          prefixIcon: const Icon(Icons.search),
          hintText: 'Tìm thông báo, tên bàn, mã đơn…',
          suffixIcon: n.search.isEmpty
              ? null
              : IconButton(
                  key: const Key('notices-search-clear'),
                  tooltip: 'Xóa tìm kiếm',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    _text.clear();
                    n.setSearch('');
                  },
                ),
        ),
      ),
      actions: [
        IconButton(
          key: const Key('notices-read-all'),
          tooltip: 'Đánh dấu tất cả đã đọc',
          onPressed: n.marking || n.count(NoticeFilter.unread) == 0
              ? null
              : n.readAll,
          icon: const Icon(Icons.done_all),
        ),
        IconButton(
          key: const Key('notices-refresh'),
          tooltip: 'Tải lại thông báo',
          onPressed: n.loading ? null : n.load,
          icon: const Icon(Icons.refresh),
        ),
      ],
      chips: [
        for (final f in n.filters)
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
    );
  }
}
