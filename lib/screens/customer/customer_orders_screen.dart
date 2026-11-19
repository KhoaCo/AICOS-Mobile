import 'package:flutter/material.dart';

import '../../controllers/customer_session_controller.dart';
import '../../models/customer_order.dart';
import '../../repositories/customer_repository.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/cancel_order_sheet.dart';
import '../../widgets/customer/customer_common.dart';
import '../../widgets/customer/customer_payment_sheet.dart';
import 'payment_receipt_screen.dart';

/// "Đơn của tôi": orders in progress first, then the history. Pay again, cancel before the bar starts, rate finished orders.
class CustomerOrdersScreen extends StatefulWidget {
  const CustomerOrdersScreen({
    required this.session,
    required this.active,
    super.key,
  });

  final CustomerSessionController session;

  /// Reloads each time the tab is shown.
  final bool active;

  @override
  State<CustomerOrdersScreen> createState() => _CustomerOrdersScreenState();
}

class _CustomerOrdersScreenState extends State<CustomerOrdersScreen> {
  late Future<List<CustomerOrder>> _orders = _repo.myOrders();

  CustomerRepository get _repo => widget.session.repository;

  @override
  void didUpdateWidget(CustomerOrdersScreen old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _refresh();
  }

  Future<void> _refresh() async {
    final next = _repo.myOrders();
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
      builder: (_) =>
          CustomerPaymentSheet(order: order, repository: _repo, branchId: ''),
    );
    if (outcome case CustomerPaid(:final receipt) when mounted) {
      await Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => PaymentReceiptScreen(receipt: receipt),
        ),
      );
    }
    if (mounted) await _refresh();
  }

  Future<void> _cancel(CustomerOrder order) async {
    final request = await showModalBottomSheet<CancelRequest>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => CancelOrderSheet(order: order),
    );
    if (request == null || !mounted) return;
    try {
      final cancelled = await _repo.cancel(order, request);
      if (mounted) {
        showCustomerMessage(
          context,
          cancelled.refundNote == null
              ? 'Đã hủy đơn ${order.shortCode}.'
              : 'Đã hủy đơn. Tiền hoàn đang chờ quản lý chi nhánh duyệt.',
        );
      }
    } on CustomerException catch (e) {
      if (mounted) showCustomerMessage(context, e.message, error: true);
    }
    if (mounted) await _refresh();
  }

  Future<void> _rate(CustomerOrder order) async {
    final result = await showModalBottomSheet<(int, String)>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => RateOrderSheet(order: order),
    );
    if (result == null || !mounted) return;
    await _repo.rate(order, result.$1, result.$2);
    if (!mounted) return;
    showCustomerMessage(context, 'Cảm ơn bạn đã đánh giá!');
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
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
                  title: 'Bạn chưa có đơn nào',
                  message:
                      'Đặt mang đi ở tab Đặt món, hoặc quét QR tại bàn để gọi món.',
                ),
              ],
            );
          }
          final open = orders.where((o) => o.status.isOpen).toList();
          final done = orders.where((o) => !o.status.isOpen).toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              if (open.isNotEmpty) const CustomerSectionTitle('Đang thực hiện'),
              for (final o in open) _card(o),
              if (done.isNotEmpty) const CustomerSectionTitle('Lịch sử'),
              for (final o in done) _card(o),
            ],
          );
        },
      ),
    );
  }

  Widget _card(CustomerOrder order) => Container(
    margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
        const SizedBox(height: 2),
        Text(
          [
            order.type == CustomerOrderType.takeaway
                ? 'Mang đi'
                : 'Tại bàn ${order.tableCode}',
            order.branchName,
            'Đặt ${customerDate(order.createdAt)}',
          ].join(' · '),
          style: const TextStyle(
            color: AppColors.onSurfaceVariant,
            fontSize: 12,
          ),
        ),
        if (order.pickupAt != null) ...[
          const SizedBox(height: 6),
          Text(
            'Nhận lúc ${customerTime(order.pickupAt!)}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 16,
              color: AppColors.primary,
            ),
          ),
        ],
        if (order.status.isOpen &&
            order.status != CustomerOrderStatus.pendingPayment) ...[
          const SizedBox(height: 10),
          CustomerOrderProgress(order: order),
        ],
        const SizedBox(height: 8),
        for (final line in order.lines)
          Text(
            '${line.quantity} × ${line.name}',
            style: const TextStyle(fontSize: 13),
          ),
        if (order.cancelReason != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'Lý do hủy: ${order.cancelReason}',
              style: const TextStyle(color: AppColors.error, fontSize: 12),
            ),
          ),
        if (order.refundNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              order.refundNote!,
              style: const TextStyle(color: AppColors.secondary, fontSize: 12),
            ),
          ),
        const Divider(height: 20),
        Row(
          children: [
            Text(
              order.paymentStatus == CustomerPaymentStatus.paid
                  ? 'Đã thanh toán'
                  : 'Chưa thanh toán',
              style: TextStyle(
                color: order.paymentStatus == CustomerPaymentStatus.paid
                    ? AppColors.tertiary
                    : AppColors.secondary,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
            const Spacer(),
            Text(
              formatVnd(order.total),
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
            ),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            if (order.status == CustomerOrderStatus.pendingPayment)
              FilledButton(
                onPressed: () => _pay(order),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primaryContainer,
                ),
                child: const Text('Thanh toán lại'),
              ),
            if (order.status.cancellable)
              TextButton(
                onPressed: () => _cancel(order),
                child: const Text('Hủy đơn'),
              ),
            if (order.status == CustomerOrderStatus.completed && !order.rated)
              OutlinedButton.icon(
                onPressed: () => _rate(order),
                icon: const Icon(Icons.star_outline, size: 18),
                label: const Text('Đánh giá'),
              ),
          ],
        ),
      ],
    ),
  );
}
