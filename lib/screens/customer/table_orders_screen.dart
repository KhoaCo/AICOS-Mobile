import 'package:flutter/material.dart';

import '../../controllers/customer_session_controller.dart';
import '../../models/customer_models.dart';
import '../../models/customer_order.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_common.dart';
import '../../widgets/customer/customer_payment_sheet.dart';
import 'payment_receipt_screen.dart';

/// "Đã gọi": the orders of the table with their progress; unpaid ones can be paid here. The status refreshes every few seconds.
class TableOrdersScreen extends StatefulWidget {
  const TableOrdersScreen({
    required this.session,
    required this.table,
    super.key,
  });

  final CustomerSessionController session;
  final TableSession table;

  @override
  State<TableOrdersScreen> createState() => _TableOrdersScreenState();
}

class _TableOrdersScreenState extends State<TableOrdersScreen> {
  late Future<List<CustomerOrder>> _orders = _load();

  Future<List<CustomerOrder>> _load() =>
      widget.session.repository.tableOrders(widget.table);

  Future<void> _refresh() async {
    final next = _load();
    setState(() {
      _orders = next;
    });
    await next;
  }

  Future<void> _pay(CustomerOrder order) async {
    final outcome = await showModalBottomSheet<CustomerPaymentOutcome>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CustomerPaymentSheet(
        order: order,
        repository: widget.session.repository,
        branchId: widget.table.branch.id,
        allowCallStaff: true,
      ),
    );
    if (!mounted) return;
    switch (outcome) {
      case CustomerPaid(:final receipt):
        await Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => PaymentReceiptScreen(receipt: receipt),
          ),
        );
      case CustomerCalledStaff(:final cash):
        await widget.session.repository.callStaff(widget.table, cash: cash);
        if (mounted) {
          showCustomerMessage(
            context,
            'Đã gọi nhân viên ra bàn ${widget.table.tableCode}.',
          );
        }
      case null:
        break;
    }
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Bàn ${widget.table.tableCode} · Đã gọi'),
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _refresh,
        child: FutureBuilder<List<CustomerOrder>>(
          future: _orders,
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final orders = snap.data!;
            if (orders.isEmpty) {
              return ListView(
                children: const [
                  CustomerEmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Bàn chưa gọi món nào',
                    message:
                        'Các đơn của bàn sẽ hiện ở đây, kể cả đơn người cùng bàn gọi.',
                  ),
                ],
              );
            }
            final paidTotal = orders
                .where((o) => o.paymentStatus == CustomerPaymentStatus.paid)
                .fold<int>(0, (s, o) => s + o.total);
            final allPaid = orders.every(
              (o) =>
                  o.paymentStatus != CustomerPaymentStatus.unpaid ||
                  !o.status.isOpen,
            );
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (allPaid)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.tertiaryFixed,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'Thanh toán thành công · đã trả ${formatVnd(paidTotal)}',
                      style: const TextStyle(
                        color: AppColors.tertiary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                for (final order in orders)
                  _OrderCard(order: order, onPay: () => _pay(order)),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onPay});

  final CustomerOrder order;
  final VoidCallback onPay;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerLowest,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.surfaceContainerHighest),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '${order.title} · ${order.shortCode}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 15,
                ),
              ),
            ),
            CustomerStatusPill(status: order.status),
          ],
        ),
        Text(
          'Gọi lúc ${customerTime(order.createdAt)} · ${formatVnd(order.total)}',
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 10),
        if (order.status != CustomerOrderStatus.pendingPayment &&
            order.status.isOpen)
          CustomerOrderProgress(order: order),
        for (final line in order.lines)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              '${line.quantity} × ${line.name}${line.options.isEmpty ? '' : ' (${line.options.join(', ')})'}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
        if (order.paymentStatus == CustomerPaymentStatus.unpaid &&
            order.status == CustomerOrderStatus.pendingPayment) ...[
          const SizedBox(height: 10),
          FilledButton(
            onPressed: onPay,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primaryContainer,
              minimumSize: const Size.fromHeight(42),
            ),
            child: const Text('Thanh toán đơn này'),
          ),
        ],
      ],
    ),
  );
}
