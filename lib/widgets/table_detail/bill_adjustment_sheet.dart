import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

class BillAdjustmentInput {
  const BillAdjustmentInput({
    required this.orderCode,
    required this.amount,
    required this.reason,
  });

  final String orderCode;
  final int amount;
  final String reason;
}

class BillAdjustmentSheet extends StatefulWidget {
  const BillAdjustmentSheet({required this.table, super.key});

  final TableModel table;

  @override
  State<BillAdjustmentSheet> createState() => _BillAdjustmentSheetState();
}

class _BillAdjustmentSheetState extends State<BillAdjustmentSheet> {
  final _amountController = TextEditingController();
  final _reasonController = TextEditingController();
  late final List<TableOrderRound> _orders = widget.table.orders
      .where((order) => order.bill?.paymentStatus == PaymentStatus.unpaid)
      .toList(growable: false);
  String? _orderCode;
  bool _isDiscount = true;

  @override
  void initState() {
    super.initState();
    _orderCode = _orders.isEmpty ? null : _orders.first.code;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          16,
          14,
          16,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Điều chỉnh bill bàn ${widget.table.code}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            const Text(
              'Yêu cầu sẽ ở trạng thái chờ quản lý duyệt, chưa đổi tổng bill.',
              style: TextStyle(color: AppColors.onSurfaceVariant, fontSize: 11),
            ),
            const SizedBox(height: 14),
            if (_orders.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: Center(
                  child: Text('Không có bill chưa thanh toán để điều chỉnh.'),
                ),
              )
            else ...[
              DropdownButtonFormField<String>(
                initialValue: _orderCode,
                decoration: const InputDecoration(labelText: 'Bill / order'),
                items: [
                  for (final order in _orders)
                    DropdownMenuItem(
                      value: order.code,
                      child: Text('${order.code} · ${_money(order.amount)}'),
                    ),
                ],
                onChanged: (value) => setState(() => _orderCode = value),
              ),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: true, label: Text('Giảm tiền')),
                  ButtonSegment(value: false, label: Text('Tăng tiền')),
                ],
                selected: {_isDiscount},
                onSelectionChanged: (values) =>
                    setState(() => _isDiscount = values.first),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _amountController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Số tiền điều chỉnh',
                  suffixText: 'đ',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reasonController,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Lý do',
                  hintText: 'Tối thiểu 5 ký tự',
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _submit,
                  icon: const Icon(Icons.send_outlined, size: 18),
                  label: const Text('Gửi yêu cầu điều chỉnh'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _submit() {
    final amount = int.tryParse(_amountController.text) ?? 0;
    final reason = _reasonController.text.trim();
    if (amount <= 0 || reason.length < 5 || _orderCode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Nhập số tiền và lý do hợp lệ.')),
      );
      return;
    }
    Navigator.pop(
      context,
      BillAdjustmentInput(
        orderCode: _orderCode!,
        amount: _isDiscount ? -amount : amount,
        reason: reason,
      ),
    );
  }
}

String _money(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
