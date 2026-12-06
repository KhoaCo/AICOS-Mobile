import 'package:flutter/material.dart';

import '../../desktop/desktop_shifts_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';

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

/// The chosen notifications under their day ("Hôm nay", "Hôm qua", a date), the newest first; the chosen one is tinted and the ones not
/// read yet are bold with a dot.
class NotificationsList extends StatelessWidget {
  const NotificationsList({
    required this.days,
    required this.selectedId,
    required this.onSelect,
    required this.emptyText,
    super.key,
  });
  final List<NoticeDay> days;
  final String? selectedId;
  final ValueChanged<String> onSelect;
  final String emptyText;

  @override
  Widget build(BuildContext context) {
    if (days.isEmpty) {
      return Center(
        child: Text(
          emptyText,
          key: const Key('notifications-empty'),
          style: const TextStyle(color: AppColors.onSurfaceVariant),
        ),
      );
    }
    return Scrollbar(
      child: ListView(
        children: [
          for (final day in days) ...[
            Container(
              key: Key('notice-day-${day.label}'),
              color: AppColors.surfaceContainerLow,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Text(
                '${day.label} · ${day.items.length}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.onSurfaceVariant,
                ),
              ),
            ),
            for (final item in day.items)
              _Row(
                item: item,
                selected: item['id'] == selectedId,
                onTap: () => onSelect(item['id'] as String),
              ),
          ],
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Text(
              'Hiển thị tối đa 30 thông báo mới nhất. Chưa cập nhật trạng thái đã đọc.',
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.item, required this.selected, required this.onTap});
  final JsonObject item;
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
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.outlineVariant.withValues(alpha: .5),
              ),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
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
                        fontWeight: unread ? FontWeight.w800 : FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${item['body'] ?? ''}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      NoticeFilter.kindLabel(item['kind']),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: foreground,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    noticeHour(item['createdAtUtc']),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.outline,
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (unread)
                    Container(
                      key: Key('notice-unread-${item['id']}'),
                      width: 9,
                      height: 9,
                      decoration: const BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
