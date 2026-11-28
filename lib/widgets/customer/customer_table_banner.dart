import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import 'customer_scope.dart';

/// Shows where the guest is sitting (branch, floor/zone, table, state) or invites them to scan. Never both.
class CustomerTableBanner extends StatelessWidget {
  const CustomerTableBanner({required this.controller, this.onMap, super.key});

  final CustomerContextController controller;
  final VoidCallback? onMap;

  @override
  Widget build(BuildContext buildContext) {
    final scope = CustomerScope.of(buildContext);
    final session = controller.session;
    if (session == null) {
      return _Card(
        color: AppColors.surfaceContainerLow,
        icon: Icons.qr_code_2,
        title: 'Chưa chọn bàn',
        message: 'Xem menu thoải mái. Quét QR trên bàn để thêm món và gọi đồ.',
        action: FilledButton.tonal(
          onPressed: () => scope.goToTab(CustomerTab.scan),
          child: const Text('Quét QR'),
        ),
      );
    }
    final status = switch (session.status) {
      TableSessionStatus.open when session.checkoutLocked =>
        'Đang chờ thanh toán',
      TableSessionStatus.open => 'Đang mở · nhận món',
      TableSessionStatus.paid => 'Đã thanh toán',
      TableSessionStatus.closed => 'Đã đóng',
    };
    final branchName = controller.branch?.name ?? '';
    return _Card(
      color: AppColors.primaryFixed.withValues(alpha: .55),
      icon: Icons.table_restaurant,
      title: 'Bàn ${session.tableCode} · ${session.floorLabel}',
      message:
          '${session.zoneLabel.trim().isEmpty ? '' : '${session.zoneLabel} · '}$branchName\n$status',
      action: onMap == null
          ? null
          : OutlinedButton.icon(
              onPressed: onMap,
              icon: const Icon(Icons.map_outlined, size: 18),
              label: const Text('Bản đồ'),
            ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.color,
    required this.icon,
    required this.title,
    required this.message,
    this.action,
  });
  final Color color;
  final IconData icon;
  final String title, message;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: AppColors.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    message,
                    style: const TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        if (action != null) ...[
          const SizedBox(height: 8),
          Align(alignment: Alignment.centerRight, child: action),
        ],
      ],
    ),
  );
}
