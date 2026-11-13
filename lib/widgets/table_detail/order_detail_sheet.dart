import 'package:flutter/material.dart';

import '../../models/order_change_request.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class OrderDetailSheet extends StatelessWidget {
  const OrderDetailSheet({
    required this.roundNumber,
    required this.order,
    required this.history,
    this.backendReadOnly = false,
    this.onOpenOrder,
    super.key,
  });

  final int roundNumber;
  final TableOrderRound order;
  final List<OrderChangeRequest> history;
  final bool backendReadOnly;
  final VoidCallback? onOpenOrder;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Chi tiết ${order.code}',
                    style: const TextStyle(
                      fontSize: 18,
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
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _Badge(label: 'Lượt $roundNumber'),
                _Badge(label: order.recordStatus.label),
                _Badge(label: 'Bar: ${order.barStatus.label}'),
              ],
            ),
            const SizedBox(height: 12),
            _Metadata(order: order, backendReadOnly: backendReadOnly),
            const SizedBox(height: 12),
            const Text(
              'DANH SÁCH MÓN',
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 7),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (var index = 0; index < order.items.length; index++) ...[
                    if (index > 0) const SizedBox(height: 7),
                    _ItemTile(
                      index: index,
                      item: order.items[index],
                      backendReadOnly: backendReadOnly,
                    ),
                  ],
                  const SizedBox(height: 14),
                  const Text(
                    'LỊCH SỬ SỬA / HỦY',
                    style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 7),
                  if (history.isEmpty)
                    Text(
                      backendReadOnly
                          ? 'Chưa có dữ liệu lịch sử sửa hoặc hủy cho lượt này.'
                          : 'Chưa có thao tác sửa hoặc hủy.',
                      style: const TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 10,
                      ),
                    )
                  else
                    for (final record in history) _HistoryTile(record: record),
                ],
              ),
            ),
            if (onOpenOrder != null) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: onOpenOrder,
                icon: const Icon(Icons.receipt_long_outlined, size: 18),
                label: const Text('Mở xử lý đơn hàng'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Metadata extends StatelessWidget {
  const _Metadata({required this.order, required this.backendReadOnly});

  final TableOrderRound order;
  final bool backendReadOnly;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Column(
      children: [
        _row('Người tạo', order.orderedBy ?? 'Chưa có dữ liệu'),
        _row('Giờ gọi món', order.orderedAt),
        _row(
          'Gửi Bar',
          order.sentToBarAt ??
              (backendReadOnly ? 'Chưa có dữ liệu thời điểm' : 'Chưa gửi'),
        ),
        _row(
          'Bar hoàn tất',
          order.barCompletedAt ??
              (backendReadOnly ? 'Chưa có dữ liệu thời điểm' : 'Chưa hoàn tất'),
        ),
        _row('Tổng tiền', _money(order.amount)),
      ],
    ),
  );

  static Widget _row(String label, String value) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
        ),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _ItemTile extends StatelessWidget {
  const _ItemTile({
    required this.index,
    required this.item,
    required this.backendReadOnly,
  });

  final int index;
  final OrderItem item;
  final bool backendReadOnly;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${index + 1}.',
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        ),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${item.name} · x${item.quantity}',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(item.options, style: const TextStyle(fontSize: 9)),
              if (item.note case final note?)
                Text('Ghi chú: $note', style: const TextStyle(fontSize: 9)),
            ],
          ),
        ),
        Flexible(
          child: Text(
            backendReadOnly ? 'Theo trạng thái đơn' : item.displayStatus,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: item.status == OrderItemStatus.cancelled
                  ? AppColors.error
                  : AppColors.secondary,
              fontSize: 8,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
}

class _HistoryTile extends StatelessWidget {
  const _HistoryTile({required this.record});

  final OrderChangeRequest record;

  @override
  Widget build(BuildContext context) => ListTile(
    dense: true,
    contentPadding: EdgeInsets.zero,
    leading: Icon(
      record.status == OrderChangeRequestStatus.completed
          ? Icons.check_circle_outline
          : Icons.pending_actions,
      color: record.status == OrderChangeRequestStatus.completed
          ? AppColors.tertiary
          : AppColors.secondary,
      size: 19,
    ),
    title: Text(
      '${record.type.label}${record.itemName == null ? '' : ' · ${record.itemName}'}',
      style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
    ),
    subtitle: Text(
      '${record.reason}\n${record.actorName} · ${_time(record.createdAt)}',
      style: const TextStyle(fontSize: 9),
    ),
    trailing: Text(
      record.status.label,
      textAlign: TextAlign.end,
      style: const TextStyle(fontSize: 8, fontWeight: FontWeight.w700),
    ),
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
    decoration: BoxDecoration(
      color: AppColors.primaryFixed.withValues(alpha: .45),
      borderRadius: BorderRadius.circular(7),
    ),
    child: Text(label, style: const TextStyle(fontSize: 9)),
  );
}

String _money(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';

String _time(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
