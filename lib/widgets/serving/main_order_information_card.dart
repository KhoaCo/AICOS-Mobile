import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../utils/display_formatters.dart';

class MainOrderInformationCard extends StatelessWidget {
  const MainOrderInformationCard({required this.order, super.key});
  final MainOrder order;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            order.code,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
          Text(order.serviceLabel),
          Text('Tạo lúc: ${mainTime(order.createdAt)}'),
          SelectableText(
            order.cashierName == null
                ? 'Nhân viên (ID): ${order.cashierId ?? 'Chưa có dữ liệu'}'
                : 'Người gọi món: ${order.cashierName}',
          ),
          if (order.customerId != null)
            SelectableText('Khách hàng (ID): ${order.customerId}'),
          Text('Đơn: ${order.statusLabel}'),
          Text('Thanh toán: ${order.paymentLabel}'),
          if (order.deliveredAt != null)
            Text('Đã giao lúc ${mainTime(order.deliveredAt!)}'),
          if (order.note?.isNotEmpty == true) Text('Ghi chú: ${order.note}'),
        ],
      ),
    ),
  );
}
