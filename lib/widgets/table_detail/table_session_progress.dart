import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

/// Each milestone has its own evidence; payment never implies serving/closing.
class TableSessionProgress extends StatelessWidget {
  const TableSessionProgress({
    required this.table,
    this.paid,
    this.due,
    this.paymentVerified = false,
    super.key,
  });
  final TableModel table;
  final int? paid, due;
  final bool paymentVerified;

  @override
  Widget build(BuildContext context) {
    final active = table.orders.where((order) => !order.isCancelled).toList();
    final served =
        active.isNotEmpty && active.every((order) => order.fullyServed);
    final serving =
        !served &&
        active.any(
          (order) => order.items.any(
            (item) =>
                item.statusKnown &&
                {
                  OrderItemStatus.ready,
                  OrderItemStatus.serving,
                  OrderItemStatus.served,
                }.contains(item.status),
          ),
        );
    final opened = table.startedAt != null || table.activeSessionId != null;
    final paymentDone =
        paymentVerified && paid != null && paid! > 0 && due == 0;
    final steps =
        <
          ({
            String label,
            IconData icon,
            bool done,
            bool current,
            String? detail,
          })
        >[
          (
            label: 'Mở phiên',
            icon: Icons.meeting_room_outlined,
            done: opened,
            current: false,
            detail: table.startedAt == null
                ? null
                : '${table.startedAt!.toLocal().hour.toString().padLeft(2, '0')}:${table.startedAt!.toLocal().minute.toString().padLeft(2, '0')}',
          ),
          (
            label: 'Gọi món',
            icon: Icons.receipt_long_outlined,
            done: active.isNotEmpty,
            current: opened && active.isEmpty,
            detail: active.isEmpty ? null : '${active.length} đơn',
          ),
          (
            label: 'Phục vụ',
            icon: Icons.room_service_outlined,
            done: served,
            current: serving,
            detail: null,
          ),
          (
            label: 'Thanh toán',
            icon: Icons.payments_outlined,
            done: paymentDone,
            current:
                paymentVerified &&
                !paymentDone &&
                paid != null &&
                paid! > 0 &&
                due != null &&
                due! > 0,
            detail: null,
          ),
          (
            label: 'Đóng phiên',
            icon: Icons.check_circle_outline,
            done: false,
            current: false,
            detail: null,
          ),
        ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Tiến trình phiên bàn',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Stack(
            children: [
              const Positioned(
                top: 17,
                left: 25,
                right: 25,
                child: Divider(height: 1, color: AppColors.outlineVariant),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final step in steps)
                    Expanded(
                      child: Semantics(
                        label:
                            '${step.label}: ${step.done
                                ? 'hoàn thành'
                                : step.current
                                ? 'đang thực hiện'
                                : 'chưa có xác nhận'}',
                        child: Column(
                          children: [
                            Container(
                              width: 34,
                              height: 34,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: step.done
                                    ? AppColors.primary
                                    : AppColors.surfaceContainerLowest,
                                border: Border.all(
                                  color: step.done || step.current
                                      ? AppColors.primary
                                      : AppColors.outlineVariant,
                                ),
                              ),
                              child: Icon(
                                step.done ? Icons.check : step.icon,
                                size: 19,
                                color: step.done
                                    ? AppColors.onPrimary
                                    : step.current
                                    ? AppColors.primary
                                    : AppColors.outline,
                              ),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              step.label,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: step.done || step.current
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: step.done || step.current
                                    ? AppColors.primary
                                    : AppColors.onSurfaceVariant,
                              ),
                            ),
                            if (step.detail != null)
                              Text(
                                step.detail!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 10,
                                  fontFamily: 'SpaceGrotesk',
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
