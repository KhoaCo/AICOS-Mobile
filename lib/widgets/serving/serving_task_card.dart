import 'package:flutter/material.dart';

import '../../models/serving_task.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class ServingTaskCard extends StatelessWidget {
  const ServingTaskCard({
    required this.task,
    required this.currentStaffName,
    required this.canManage,
    required this.onViewDetails,
    required this.onClaim,
    required this.onRelease,
    required this.onServed,
    super.key,
  });

  final ServingTask task;
  final String currentStaffName;
  final bool canManage;
  final VoidCallback onViewDetails;
  final VoidCallback onClaim;
  final VoidCallback onRelease;
  final VoidCallback onServed;

  bool get _ownedByCurrentStaff => task.assignee == currentStaffName;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: _statusColor.withValues(alpha: .12),
                child: Icon(
                  Icons.room_service_outlined,
                  color: _statusColor,
                  size: 20,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Bàn ${task.tableCode} · ${task.orderCode}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      task.item.status.label,
                      style: TextStyle(
                        color: _statusColor,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'x${task.item.quantity}',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontFamily: 'SpaceGrotesk',
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Xem chi tiết đơn hàng',
                    visualDensity: VisualDensity.compact,
                    onPressed: onViewDetails,
                    icon: const Icon(Icons.visibility_outlined, size: 20),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            task.item.name,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          Text(
            task.item.options,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
          if (task.item.note case final note?)
            Text(
              'Ghi chú: $note',
              style: const TextStyle(color: AppColors.secondary, fontSize: 10),
            ),
          if (task.assignee case final assignee?) ...[
            const SizedBox(height: 7),
            Text(
              'Người nhận: $assignee',
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          _actions(),
        ],
      ),
    );
  }

  Widget _actions() {
    if (!canManage) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          onPressed: onViewDetails,
          icon: const Icon(Icons.visibility_outlined, size: 18),
          label: const Text('Xem chi tiết'),
        ),
      );
    }
    return switch (task.item.status) {
      OrderItemStatus.ready => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onClaim,
          icon: const Icon(Icons.back_hand_outlined, size: 18),
          label: const Text('Nhận phục vụ món'),
        ),
      ),
      OrderItemStatus.serving when _ownedByCurrentStaff => Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: onRelease,
              child: const Text('Không thể phục vụ'),
            ),
          ),
          const SizedBox(width: 7),
          Expanded(
            child: FilledButton(
              onPressed: onServed,
              child: const Text('Đã phục vụ'),
            ),
          ),
        ],
      ),
      OrderItemStatus.serving => _InfoLabel(
        icon: Icons.lock_person_outlined,
        label: 'Đã được ${task.assignee ?? 'nhân viên khác'} nhận',
      ),
      OrderItemStatus.served => const _InfoLabel(
        icon: Icons.check_circle_outline,
        label: 'Đã phục vụ tại bàn',
      ),
      OrderItemStatus.waiting => const _InfoLabel(
        icon: Icons.hourglass_empty,
        label: 'Đang chờ Bar tiếp nhận',
      ),
      OrderItemStatus.preparing => const _InfoLabel(
        icon: Icons.coffee_maker_outlined,
        label: 'Bar đang pha chế',
      ),
      _ => const SizedBox.shrink(),
    };
  }

  Color get _statusColor => switch (task.item.status) {
    OrderItemStatus.ready => AppColors.tertiary,
    OrderItemStatus.serving => AppColors.secondary,
    OrderItemStatus.served => AppColors.outline,
    _ => AppColors.primary,
  };
}

class _InfoLabel extends StatelessWidget {
  const _InfoLabel({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Icon(icon, color: AppColors.onSurfaceVariant, size: 17),
      const SizedBox(width: 6),
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    ],
  );
}
