import 'package:flutter/material.dart';

import '../../models/table_model.dart';
import '../../theme/app_theme.dart';

enum BillPaymentActionType {
  requestPayment,
  issueAndPrint,
  reprint,
  confirmPayment,
  closeBill,
}

class BillPaymentAction {
  const BillPaymentAction({required this.order, required this.type});

  final TableOrderRound order;
  final BillPaymentActionType type;
}

class BillPaymentSheet extends StatelessWidget {
  const BillPaymentSheet({
    required this.table,
    required this.canManagePayments,
    required this.onAction,
    super.key,
  });

  final TableModel table;
  final bool canManagePayments;
  final ValueChanged<BillPaymentAction> onAction;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: .72,
        minChildSize: .45,
        maxChildSize: .92,
        builder: (context, scrollController) => Column(
          children: [
            const SizedBox(height: 10),
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 8, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Bill & thanh toán · Bàn ${table.code}',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          'Còn ${_formatMoney(table.unpaidAmount)} chưa thanh toán',
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Đóng',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                controller: scrollController,
                padding: const EdgeInsets.all(16),
                itemCount: table.orders.length,
                separatorBuilder: (_, _) => const SizedBox(height: 10),
                itemBuilder: (context, index) => _BillCard(
                  round: index + 1,
                  order: table.orders[index],
                  canManagePayments: canManagePayments,
                  onAction: onAction,
                ),
              ),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 16,
                    color: AppColors.secondary,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Dữ liệu hiện dùng mock state. Thanh toán QR luôn ở trạng thái Chờ xác nhận cho đến khi Thu ngân xác nhận tiền đã vào.',
                      style: TextStyle(
                        color: AppColors.onSurfaceVariant,
                        fontSize: 10,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BillCard extends StatelessWidget {
  const _BillCard({
    required this.round,
    required this.order,
    required this.canManagePayments,
    required this.onAction,
  });

  final int round;
  final TableOrderRound order;
  final bool canManagePayments;
  final ValueChanged<BillPaymentAction> onAction;

  @override
  Widget build(BuildContext context) {
    final bill = order.bill;
    final paymentStatus = bill?.paymentStatus ?? PaymentStatus.unpaid;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Lượt $round · ${order.code}',
                  style: const TextStyle(
                    color: AppColors.primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                _formatMoney(order.amount),
                style: const TextStyle(
                  color: AppColors.primary,
                  fontFamily: 'SpaceGrotesk',
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          _StatusLine(
            label: 'In bill',
            value: bill?.printStatus.label ?? BillPrintStatus.notIssued.label,
          ),
          _StatusLine(label: 'Thanh toán', value: paymentStatus.label),
          const SizedBox(height: 9),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              if (canManagePayments &&
                  (bill == null ||
                      bill.printStatus == BillPrintStatus.notIssued ||
                      bill.printStatus == BillPrintStatus.failed))
                _ActionButton(
                  label: bill?.printStatus == BillPrintStatus.failed
                      ? 'In lại bill'
                      : 'Phát hành & in bill',
                  icon: Icons.print_outlined,
                  onPressed: () => onAction(
                    BillPaymentAction(
                      order: order,
                      type: bill?.printStatus == BillPrintStatus.failed
                          ? BillPaymentActionType.reprint
                          : BillPaymentActionType.issueAndPrint,
                    ),
                  ),
                )
              else if (canManagePayments &&
                  bill != null &&
                  bill.printStatus == BillPrintStatus.succeeded)
                _ActionButton(
                  label: 'In lại bill',
                  icon: Icons.print_outlined,
                  onPressed: () => onAction(
                    BillPaymentAction(
                      order: order,
                      type: BillPaymentActionType.reprint,
                    ),
                  ),
                ),
              if (canManagePayments &&
                  bill != null &&
                  paymentStatus == PaymentStatus.unpaid)
                _ActionButton(
                  label: 'Xác nhận thanh toán',
                  icon: Icons.payments_outlined,
                  primary: true,
                  onPressed: () => onAction(
                    BillPaymentAction(
                      order: order,
                      type: BillPaymentActionType.confirmPayment,
                    ),
                  ),
                ),
              if (canManagePayments && paymentStatus == PaymentStatus.paid)
                _ActionButton(
                  label: 'Đóng bill',
                  icon: Icons.lock_outline,
                  onPressed: () => onAction(
                    BillPaymentAction(
                      order: order,
                      type: BillPaymentActionType.closeBill,
                    ),
                  ),
                ),
              if (paymentStatus == PaymentStatus.awaitingConfirmation)
                canManagePayments
                    ? _ActionButton(
                        label: 'Xác nhận tiền đã vào',
                        icon: Icons.verified_outlined,
                        primary: true,
                        onPressed: () => onAction(
                          BillPaymentAction(
                            order: order,
                            type: BillPaymentActionType.confirmPayment,
                          ),
                        ),
                      )
                    : const Chip(
                        avatar: Icon(Icons.hourglass_top, size: 15),
                        label: Text('Đang chờ xác nhận'),
                        visualDensity: VisualDensity.compact,
                      ),
              if (!canManagePayments &&
                  bill != null &&
                  paymentStatus == PaymentStatus.unpaid)
                _ActionButton(
                  label: 'Gửi yêu cầu thanh toán',
                  icon: Icons.notification_important_outlined,
                  primary: true,
                  onPressed: () => onAction(
                    BillPaymentAction(
                      order: order,
                      type: BillPaymentActionType.requestPayment,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 4),
    child: Row(
      children: [
        SizedBox(
          width: 76,
          child: Text(
            label,
            style: const TextStyle(
              color: AppColors.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _ActionButton extends StatelessWidget {
  const _ActionButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.primary = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;
  final bool primary;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 38,
    child: primary
        ? FilledButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 17),
            label: Text(label, style: const TextStyle(fontSize: 10)),
          )
        : OutlinedButton.icon(
            onPressed: onPressed,
            icon: Icon(icon, size: 17),
            label: Text(label, style: const TextStyle(fontSize: 10)),
          ),
  );
}

String _formatMoney(int value) =>
    '${value.toString().replaceAllMapped(RegExp(r'(?=(\d{3})+(?!\d))'), (_) => '.')}đ';
