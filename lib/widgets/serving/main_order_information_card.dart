import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';
import '../../theme/app_theme.dart';

class MainOrderInformationCard extends StatelessWidget {
  const MainOrderInformationCard({
    required this.order,
    this.billStatusLabel,
    super.key,
  });
  final MainOrder order;
  final String? billStatusLabel;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            order.code,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
              fontFamily: 'SpaceGrotesk',
            ),
          ),
          Text(order.serviceLabel),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _StatusLabel(
                text: 'Đơn: ${order.statusLabel}',
                color: order.isVoid ? AppColors.error : AppColors.primary,
              ),
              _StatusLabel(
                text:
                    'Thanh toán: ${billStatusLabel ?? (order.type == 'DineIn' ? 'Chưa xác minh hóa đơn phiên' : order.paymentLabel)}',
                color:
                    (order.type == 'DineIn'
                        ? {
                            'Đã thanh toán',
                            'Đã đóng hóa đơn',
                          }.contains(billStatusLabel)
                        : order.paymentStatus == 'Paid')
                    ? AppColors.tertiary
                    : AppColors.secondary,
              ),
            ],
          ),
          const Divider(height: 26),
          Text('Tạo lúc: ${mainTime(order.createdAt)}'),
          if (order.type == 'DineIn')
            SelectableText('Phiên: ${order.sessionId ?? 'Chưa có dữ liệu'}'),
          SelectableText(
            order.cashierName == null
                ? 'Nhân viên (ID): ${order.cashierId ?? 'Chưa có dữ liệu'}'
                : 'Người gọi món: ${order.cashierName}',
          ),
          if (order.customerId != null)
            SelectableText('Khách hàng (ID): ${order.customerId}'),
          if (order.deliveredAt != null)
            Text('Đã giao lúc ${mainTime(order.deliveredAt!)}'),
          if (order.note?.isNotEmpty == true) Text('Ghi chú: ${order.note}'),
        ],
      ),
    ),
  );
}

class _StatusLabel extends StatelessWidget {
  const _StatusLabel({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
    decoration: BoxDecoration(
      color: color.withValues(alpha: .08),
      borderRadius: BorderRadius.circular(9),
    ),
    child: Text(
      text,
      style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600),
    ),
  );
}
