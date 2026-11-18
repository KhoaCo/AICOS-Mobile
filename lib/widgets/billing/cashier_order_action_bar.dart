import 'package:flutter/material.dart';

/// Dine-in exposes only the aggregate session bill, never per-order collection.
class CashierOrderActionBar extends StatelessWidget {
  const CashierOrderActionBar({
    required this.dineIn,
    required this.onHistory,
    this.onBill,
    this.onEstimate,
    this.onPay,
    this.onInvoice,
    this.onQr,
    this.cashPending = false,
    super.key,
  });
  final bool dineIn;
  final bool cashPending;
  final VoidCallback? onBill, onHistory, onEstimate, onPay, onInvoice, onQr;
  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (dineIn)
            FilledButton.icon(
              onPressed: onBill,
              icon: const Icon(Icons.receipt_long),
              label: const Text('Xem hóa đơn phiên bàn'),
            )
          else ...[
            if (onQr != null)
              OutlinedButton.icon(
                onPressed: onQr,
                icon: const Icon(Icons.qr_code_2),
                label: const Text('QR Pay'),
              ),
            OutlinedButton(
              onPressed: onEstimate,
              child: const Text('In tạm tính'),
            ),
            if (onInvoice != null)
              FilledButton(
                onPressed: onInvoice,
                child: const Text('In hóa đơn'),
              )
            else
              FilledButton(
                onPressed: onPay,
                child: Text(
                  cashPending ? 'Kiểm tra xác nhận tiền mặt' : 'Thanh toán',
                ),
              ),
          ],
          OutlinedButton.icon(
            onPressed: onHistory,
            icon: const Icon(Icons.history),
            label: const Text('Xem lịch sử'),
          ),
        ],
      ),
    ),
  );
}
