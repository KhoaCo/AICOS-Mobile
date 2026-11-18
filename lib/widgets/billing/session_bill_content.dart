import 'package:flutter/material.dart';

import '../../models/session_bill_view.dart';
import '../../models/table_model.dart';
import '../../theme/app_theme.dart';
import 'bill_items_card.dart';
import '../table_detail/table_information_card.dart';
import 'payment_method_sheet.dart' show PaymentMethod;
import 'session_bill_orders.dart';
import 'session_bill_payment_details.dart';

class SessionBillContent extends StatelessWidget {
  const SessionBillContent({
    required this.table,
    required this.amounts,
    required this.onOpenOrder,
    required this.method,
    required this.onMethodChanged,
    required this.canManageBill,
    this.isDemo = false,
    this.footer,
    this.onDemoTools,
    this.paymentReview,
    this.paymentStatusLabel,
    this.backendMessage,
    this.billLines,
    this.paid = false,
    this.qrAvailable = false,
    this.showPaymentMethods = true,
    super.key,
  });
  final TableModel table;
  final SessionBillAmounts amounts;
  final ValueChanged<TableOrderRound>? onOpenOrder;
  final PaymentMethod method;
  final ValueChanged<PaymentMethod>? onMethodChanged;
  final bool canManageBill, isDemo;
  final bool paid;
  final bool qrAvailable;
  final bool showPaymentMethods;
  final Widget? footer;
  final VoidCallback? onDemoTools;
  final Widget? paymentReview;
  final String? paymentStatusLabel, backendMessage;
  final List<SessionBillLine>? billLines;

  @override
  Widget build(BuildContext context) {
    final lines = billLines ?? sessionBillLines(table);
    final quantity = lines.fold(0, (sum, line) => sum + line.item.quantity);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TableInformationCard(table: table, unassignedLabel: 'Chưa có dữ liệu'),
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Wrap(
            spacing: 4,
            children: [
              const Text('Thanh toán:'),
              Text(
                paymentStatusLabel ??
                    (isDemo ? 'Dữ liệu Demo' : 'Chưa xác minh'),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Text(
          backendMessage ??
              (isDemo
                  ? 'Chế độ Demo — chưa phải hóa đơn Backend.'
                  : 'Chưa có hóa đơn thanh toán được xác minh. Các khoản chưa được cung cấp sẽ không được tính là 0.'),
          style: const TextStyle(
            fontSize: 11,
            color: AppColors.onSurfaceVariant,
          ),
        ),
        _Heading('Tổng hợp đơn trong phiên (${table.orders.length})'),
        if (table.orders.isEmpty)
          const Text('Phiên chưa có đơn hàng.')
        else
          SessionBillOrders(
            orders: table.orders,
            onOpenOrder: onOpenOrder,
            lines: billLines,
          ),
        _Heading('Danh sách món ($quantity)'),
        if (lines.isEmpty)
          const Text('Chưa có món trong hóa đơn phiên.')
        else
          BillItemsCard(lines: lines),
        const _Heading('Chi tiết thanh toán'),
        SessionBillPaymentDetails(
          amounts: amounts,
          quantity: quantity,
          showCollected: canManageBill,
        ),
        ?paymentReview,
        if (canManageBill && !paid && showPaymentMethods) ...[
          const _Heading('Thanh toán'),
          SizedBox(
            width: double.infinity,
            child: SegmentedButton<PaymentMethod>(
              showSelectedIcon: false,
              selected: {method},
              segments: [
                const ButtonSegment(
                  value: PaymentMethod.cash,
                  icon: Icon(Icons.payments_outlined, size: 21),
                  label: Text('Tiền mặt'),
                ),
                ButtonSegment(
                  value: PaymentMethod.qr,
                  enabled: qrAvailable || isDemo,
                  icon: const Icon(Icons.qr_code_2, size: 21),
                  label: const Text('Thanh toán QR'),
                ),
              ],
              onSelectionChanged: onMethodChanged == null
                  ? null
                  : (values) => onMethodChanged!(values.single),
              style: const ButtonStyle(
                textStyle: WidgetStatePropertyAll(
                  TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text(
              'Thanh toán chung theo phiên, không thu riêng từng lượt tại bàn. Chỉ ghi nhận PAID sau khi Backend xác minh giao dịch.',
              style: TextStyle(fontSize: 11, color: AppColors.outline),
            ),
          ),
        ],
        ?footer,
        if (onDemoTools != null)
          TextButton(
            onPressed: onDemoTools,
            child: const Text('Công cụ bill Demo'),
          ),
        const SizedBox(height: 16),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 12),
    child: Row(
      children: [
        Container(
          width: 3,
          height: 20,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}
