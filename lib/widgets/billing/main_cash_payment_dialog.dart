import 'package:flutter/material.dart';
import '../../models/main_cash_payment.dart';
import '../../models/main_operations.dart';
import '../create_order/customization_options.dart';
import 'cash_collection_form.dart';

class MainCashPaymentDialog extends StatelessWidget {
  const MainCashPaymentDialog({required this.order, super.key});
  final MainOrder order;
  @override
  Widget build(BuildContext context) => CashCollectionForm(
    amount: order.amount,
    billCode: order.code,
    orderStyle: true,
    scopeLabel:
        'Ch\u1ec9 thu ti\u1ec1n \u0111\u01a1n mang v\u1ec1 n\u00e0y. Hệ thống x\u00e1c nh\u1eadn th\u00e0nh c\u00f4ng m\u1edbi ghi nh\u1eadn \u0111\u00e3 thanh to\u00e1n.',
  );
}

Future<bool> confirmCashRetry(
  BuildContext context,
  MainCashAttempt attempt,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kiểm tra xác nhận trước'),
        content: Text(
          'Gửi lại cùng xác nhận ${formatOrderMoney(attempt.amount)}, '
          'tiền khách đưa ${formatOrderMoney(attempt.tendered)}. Không thu thêm tiền từ khách.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Gửi lại xác nhận'),
          ),
        ],
      ),
    ) ==
    true;
