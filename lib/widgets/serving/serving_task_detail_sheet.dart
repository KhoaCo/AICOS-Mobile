import 'package:flutter/material.dart';

import '../../models/serving_task.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class ServingTaskDetailSheet extends StatelessWidget {
  const ServingTaskDetailSheet({required this.task, super.key});

  final ServingTask task;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Chi tiết đơn hàng',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 19,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Đóng',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            const Divider(),
            _DetailRow(label: 'Bàn', value: task.tableCode),
            _DetailRow(label: 'Mã order', value: task.orderCode),
            _DetailRow(
              label: 'Người tạo',
              value: task.orderedBy ?? 'Chưa có dữ liệu',
            ),
            _DetailRow(label: 'Giờ gọi món', value: task.orderedAt),
            _DetailRow(
              label: 'Trạng thái',
              value: task.item.status.label,
              strong: true,
            ),
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _DetailRow(label: 'Món', value: task.item.name),
                  _DetailRow(label: 'Số lượng', value: '${task.item.quantity}'),
                  _DetailRow(label: 'Tùy chọn', value: task.item.options),
                  _DetailRow(
                    label: 'Ghi chú',
                    value: task.item.note ?? 'Không có',
                  ),
                ],
              ),
            ),
            if (task.assignee case final assignee?) ...[
              const SizedBox(height: 8),
              _DetailRow(label: 'Người nhận', value: assignee),
            ],
            const SizedBox(height: 12),
            const Text(
              'MỐC THỜI GIAN',
              style: TextStyle(
                color: AppColors.secondary,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            _TimelineRow(
              label: 'Gửi Bar',
              value: task.sentToBarAt ?? 'Chưa có dữ liệu',
              completed: task.sentToBarAt != null,
            ),
            _TimelineRow(
              label: 'Bar hoàn tất',
              value: task.barCompletedAt ?? task.barStatus.label,
              completed: task.barCompletedAt != null,
            ),
            _TimelineRow(
              label: 'Nhận phục vụ',
              value: task.claimedAt ?? 'Chưa nhận',
              completed: task.claimedAt != null,
            ),
            _TimelineRow(
              label: 'Đã phục vụ',
              value: task.servedAt ?? 'Chưa hoàn tất',
              completed: task.servedAt != null,
              isLast: true,
            ),
            const SizedBox(height: 12),
            const Text(
              'BILL & THANH TOÁN',
              style: TextStyle(
                color: AppColors.secondary,
                fontSize: 10,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            _DetailRow(
              label: 'Mã bill',
              value: task.billCode ?? 'Chưa phát hành',
            ),
            _DetailRow(
              label: 'Trạng thái in',
              value: task.billPrintStatus?.label ?? 'Chưa phát hành',
            ),
            _DetailRow(
              label: 'Thanh toán',
              value: task.paymentStatus?.label ?? 'Chưa thanh toán',
              strong: true,
            ),
            const SizedBox(height: 10),
            const Text(
              'Thông tin chỉ dùng để theo dõi. Trạng thái pha chế do Bar cập nhật; quyền nhận và xác nhận phục vụ phụ thuộc vai trò nhân viên.',
              style: TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  const _TimelineRow({
    required this.label,
    required this.value,
    required this.completed,
    this.isLast = false,
  });

  final String label;
  final String value;
  final bool completed;
  final bool isLast;

  @override
  Widget build(BuildContext context) {
    final color = completed ? AppColors.tertiary : AppColors.outline;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 22,
          child: Column(
            children: [
              Icon(
                completed ? Icons.check_circle : Icons.radio_button_unchecked,
                size: 17,
                color: color,
              ),
              if (!isLast)
                Container(
                  width: 1,
                  height: 24,
                  color: AppColors.outlineVariant,
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 11),
            child: Row(
              children: [
                Expanded(
                  child: Text(label, style: const TextStyle(fontSize: 12)),
                ),
                Flexible(
                  child: Text(
                    value,
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      color: color,
                      fontFamily: 'SpaceGrotesk',
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: AppColors.onSurface,
                fontSize: 13,
                fontWeight: strong ? FontWeight.w700 : FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
