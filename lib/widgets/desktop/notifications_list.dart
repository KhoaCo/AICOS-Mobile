import 'package:flutter/material.dart';

import '../../desktop/desktop_shifts_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'table_pager.dart';

/// The icon and tint of a kind of notification.
(IconData, Color, Color) noticeStyle(Object? kind) => switch (kind) {
  'OrderReady' => (
    Icons.local_cafe_outlined,
    AppColors.tertiaryFixed,
    AppColors.tertiary,
  ),
  'TableBillRequested' => (
    Icons.receipt_long_outlined,
    const Color(0xFFFCE8C8),
    const Color(0xFF7A4A12),
  ),
  'NewOrder' => (
    Icons.add_shopping_cart_outlined,
    AppColors.primaryFixed,
    AppColors.primary,
  ),
  'Remake' => (
    Icons.replay_outlined,
    const Color(0xFFFCE8C8),
    const Color(0xFF7A4A12),
  ),
  _ => (
    Icons.notifications_active_outlined,
    AppColors.primaryFixed,
    AppColors.primary,
  ),
};

/// The time of a notification as hours and minutes in the local zone, or "" when the Backend did not say.
String noticeHour(Object? iso) {
  final t = DateTime.tryParse(iso?.toString() ?? '');
  return t == null ? '' : hourMinute(t.toLocal());
}

String _two(int n) => n.toString().padLeft(2, '0');

/// How long ago a notification came, as the list shows it: "Vừa xong", "8 phút trước", then the hour for the rest of today and the
/// day with the hour before that. "" when the Backend did not say.
String noticeAgo(Object? iso, DateTime now) {
  final parsed = DateTime.tryParse(iso?.toString() ?? '');
  if (parsed == null) return '';
  final t = parsed.toLocal();
  final gap = now.difference(t);
  if (!gap.isNegative && gap.inMinutes < 1) return 'Vừa xong';
  if (!gap.isNegative && gap.inMinutes < 60) {
    return '${gap.inMinutes} phút trước';
  }
  final today = t.year == now.year && t.month == now.month && t.day == now.day;
  return today
      ? hourMinute(t)
      : '${_two(t.day)}/${_two(t.month)} ${hourMinute(t)}';
}

/// The page of notifications on screen, the newest first, with the foot that says which ones and turns the page. A notification not read
/// yet has a dot at its left and a bold title; the chosen one is tinted.
class NotificationsList extends StatelessWidget {
  const NotificationsList({
    required this.notifications,
    required this.onSelect,
    required this.emptyText,
    super.key,
  });
  final DesktopNotificationsController notifications;
  final ValueChanged<String> onSelect;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    final n = notifications;
    final shown = n.shown;
    final rows = n.pageRows;
    final current = n.page.clamp(0, n.pageCount - 1);
    final first = current * DesktopNotificationsController.pageSize;
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Text(
            'Danh sách thông báo',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
        ),
        const Divider(height: 1, color: AppColors.outlineVariant),
        Expanded(
          child: shown.isEmpty
              ? Center(
                  child: Text(
                    emptyText,
                    key: const Key('notifications-empty'),
                    style: const TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                )
              : Scrollbar(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final item in rows)
                          _Row(
                            item: item,
                            now: now,
                            selected: item['id'] == n.selectedId,
                            onTap: () => onSelect(item['id'] as String),
                          ),
                      ],
                    ),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 12, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  shown.isEmpty
                      ? 'Hiển thị 0 thông báo'
                      : 'Hiển thị ${first + 1}–${first + rows.length} / ${shown.length} thông báo',
                  key: const Key('notices-showing'),
                  style: const TextStyle(color: AppColors.onSurfaceVariant),
                ),
              ),
              if (n.pageCount > 1)
                TablePager(
                  keyPrefix: 'notices',
                  current: current,
                  pageCount: n.pageCount,
                  onPage: n.setPage,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.item,
    required this.now,
    required this.selected,
    required this.onTap,
  });
  final JsonObject item;
  final DateTime now;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (icon, background, foreground) = noticeStyle(item['kind']);
    final unread = item['isRead'] != true;
    return Material(
      color: selected ? AppColors.primaryFixed : Colors.transparent,
      child: InkWell(
        key: Key('notification-${item['id']}'),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 68),
          padding: const EdgeInsets.fromLTRB(8, 10, 16, 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.outlineVariant.withValues(alpha: .5),
              ),
            ),
          ),
          child: Row(
            children: [
              // The dot has its own room at the left, so the icons of read and unread rows line up.
              SizedBox(
                width: 16,
                child: unread
                    ? Center(
                        child: Container(
                          key: Key('notice-unread-${item['id']}'),
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.secondary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      )
                    : null,
              ),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: background,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: foreground, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${item['title'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${item['body'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                noticeAgo(item['createdAtUtc'], now),
                key: Key('notice-time-${item['id']}'),
                style: const TextStyle(fontSize: 13, color: AppColors.outline),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
