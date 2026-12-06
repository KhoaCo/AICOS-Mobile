import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../desktop/desktop_shifts_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'notifications_list.dart';

/// The chosen notification in full, with a button to the page where it is dealt with (a ready order: Đơn hàng, where it is handed over;
/// a bill asked for: Sơ đồ bàn). [onBack] (a narrow window) goes back to the list.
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
    final target = switch (n['kind']) {
      'OrderReady' => CashierSection.takeaway,
      'TableBillRequested' => CashierSection.tables,
      _ => null,
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (onBack != null)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              key: const Key('notifications-back'),
              onPressed: onBack,
              icon: const Icon(Icons.arrow_back, size: 18),
              label: const Text('Danh sách thông báo'),
            ),
          ),
        Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: foreground, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${n['title'] ?? ''}',
                    key: const Key('notification-title'),
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    '${NoticeFilter.kindLabel(n['kind'])} · ${created == null ? 'chưa rõ giờ' : mainTime(created)}',
                    style: const TextStyle(color: AppColors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text('${n['body'] ?? ''}'),
        ),
        if (target != null) ...[
          const SizedBox(height: 16),
          FilledButton.icon(
            key: const Key('notice-open'),
            onPressed: () => onOpen(target),
            icon: const Icon(Icons.open_in_new, size: 18),
            label: Text('Mở ${target.label}'),
          ),
        ],
      ],
    );
  }
}
