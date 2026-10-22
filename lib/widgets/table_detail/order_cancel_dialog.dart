import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class OrderCancelDialog extends StatefulWidget {
  const OrderCancelDialog({required this.order, super.key});

  final TableOrderRound order;

  @override
  State<OrderCancelDialog> createState() => _OrderCancelDialogState();
}

class _OrderCancelDialogState extends State<OrderCancelDialog> {
  final _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDirect = widget.order.cancelOrderMode == OrderChangeMode.direct;
    return AlertDialog(
      title: Text(
        isDirect ? 'Hủy ${widget.order.code}?' : 'Yêu cầu hủy order?',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            isDirect
                ? 'Order chưa gửi Bar. Toàn bộ món sẽ được đánh dấu Đã hủy và tổng tiền về 0đ.'
                : 'Order đã gửi Bar. Yêu cầu chỉ ở trạng thái chờ, chưa tự hủy món hoặc thay đổi bill.',
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reasonController,
            minLines: 2,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Lý do hủy',
              hintText: 'Tối thiểu 5 ký tự',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Đóng'),
        ),
        FilledButton(
          onPressed: _submit,
          style: FilledButton.styleFrom(backgroundColor: AppColors.error),
          child: Text(isDirect ? 'Xác nhận hủy' : 'Gửi yêu cầu hủy'),
        ),
      ],
    );
  }

  void _submit() {
    final reason = _reasonController.text.trim();
    if (reason.length < 5) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nhập lý do tối thiểu 5 ký tự.')),
      );
      return;
    }
    Navigator.pop(context, reason);
  }
}
