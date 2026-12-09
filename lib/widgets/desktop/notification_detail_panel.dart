import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_shifts_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'notifications_list.dart';

String _two(int n) => n.toString().padLeft(2, '0');

/// "05/12/2026 • 10:25".
String _stamp(DateTime t) =>
    '${_two(t.day)}/${_two(t.month)}/${t.year} • ${hourMinute(t)}';

/// The chosen notification in full: whether it was read, its kind and time, the title and the text, and at the foot a button to the page
/// where it is dealt with (a ready order: Đơn mang về, where it is handed over; a bill asked for: Sơ đồ bàn). [onBack] (a narrow
/// window) goes back to the list.
class NotificationDetailPanel extends StatelessWidget {
  const NotificationDetailPanel({
    required this.item,
    required this.onOpen,
    this.onBack,
    super.key,
  });
  final JsonObject? item;
  final ValueChanged<CashierSection> onOpen;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final n = item;
    if (n == null) {
      return const DesktopMessageView(
        icon: Icons.touch_app_outlined,
        title: 'Chọn một thông báo',
        message: 'Nội dung đầy đủ hiện ở đây.',
      );
    }
    final (icon, background, foreground) = noticeStyle(n['kind']);
    final created = DateTime.tryParse('${n['createdAtUtc']}')?.toLocal();
    final unread = n['isRead'] != true;
    final target = switch (n['kind']) {
      'OrderReady' => CashierSection.takeaway,
      'TableBillRequested' => CashierSection.tables,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
          child: Row(
            children: [
              if (onBack != null)
                IconButton(
                  key: const Key('notifications-back'),
                  tooltip: 'Danh sách thông báo',
                  visualDensity: VisualDensity.compact,
                  onPressed: onBack,
                  icon: const Icon(Icons.arrow_back),
                ),
              const Expanded(
                child: Text(
                  'Chi tiết thông báo',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
              DesktopChip(
                unread ? 'Chưa đọc' : 'Đã đọc',
                key: const Key('notification-state'),
                color: unread
                    ? AppColors.secondaryContainer
                    : AppColors.surfaceContainerLow,
                onColor: unread
                    ? AppColors.onSecondaryContainer
                    : AppColors.onSurfaceVariant,
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: AppColors.outlineVariant),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: background,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 15, color: foreground),
                        const SizedBox(width: 5),
                        Text(
                          NoticeFilter.kindLabel(n['kind']),
                          key: const Key('notification-kind'),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: foreground,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Flexible(
                    child: Text(
                      created == null ? 'chưa rõ giờ' : _stamp(created),
                      key: const Key('notification-time'),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                '${n['title'] ?? ''}',
                key: const Key('notification-title'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.outlineVariant),
                ),
                child: Text(
                  '${n['body'] ?? ''}',
                  key: const Key('notification-body'),
                  style: const TextStyle(fontSize: 15, height: 1.4),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Hệ thống chưa cho đánh dấu đã đọc từ máy này.',
                key: Key('notification-read-note'),
                style: TextStyle(fontSize: 12, color: AppColors.outline),
              ),
            ],
          ),
        ),
        if (target != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: FilledButton.icon(
              key: const Key('notice-open'),
              onPressed: () => onOpen(target),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: Text('Mở ${target.label}'),
            ),
          ),
      ],
    );
  }
}
