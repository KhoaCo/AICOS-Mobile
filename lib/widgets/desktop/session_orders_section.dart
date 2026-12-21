import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/main_operations.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import 'desktop_state_views.dart';
import 'order_cancellation_dialog.dart';

/// The orders of the selected table's session: what was ordered, in what state, and the hand-over of each order that is ready. Also the
/// reasons the Backend gives when the session cannot be ended yet.
class SessionOrdersSection extends StatelessWidget {
  const SessionOrdersSection({
    required this.controller,
    required this.table,
    super.key,
  });
  final DesktopCashierController controller;
  final MainDiningTable table;

  /// A cancel request can be tried on any order still being worked on; the Backend says whether it is allowed.
  bool _canCancel(MainOrder order) =>
      !order.isVoid &&
      order.status != 'Completed' &&
      controller.sessionOf(table) != null;

  Future<void> _cancel(BuildContext context, MainOrder order) async {
    final session = controller.sessionOf(table);
    if (session == null) return;
    await showOrderCancellationDialog(
      context,
      repository: controller.operations.orderCancellation(
        order.id,
        session.id,
        controller.branchId,
      ),
      lineRepository: controller.operations.orderLineCancellation(
        order.id,
        session.id,
        controller.branchId,
      ),
      order: order,
    );
    await controller.reloadBill();
  }

  Future<void> _serve(BuildContext context, MainOrder order) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Giao món cho bàn?'),
        content: Text(
          'Đơn ${order.code} cho bàn ${table.code}. Hệ thống ghi nhận đã giao món; không hoàn tác trong ứng dụng này.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            key: const Key('serve-confirm'),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Đã giao món'),
          ),
        ],
      ),
    );
    if (ok == true) await controller.serveOrder(order);
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 8, bottom: 6),
          child: Text(
            'Đơn của phiên',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        ),
        if (c.serveProblem != null)
          DesktopBanner(
            message: c.serveProblem!,
            isError: true,
            onClose: c.dismissServe,
          ),
        if (c.serveNotice != null)
          DesktopBanner(message: c.serveNotice!, onClose: c.dismissServe),
        if (c.ordersError != null)
          Text(
            c.ordersError!,
            key: const Key('session-orders-error'),
            style: const TextStyle(color: AppColors.error),
          ),
        if (c.ordersError == null && c.sessionOrders.isEmpty)
          const Text(
            'Chưa có đơn nào trong phiên này.',
            key: Key('session-orders-empty'),
            style: TextStyle(color: AppColors.onSurfaceVariant),
          ),
        for (final order in c.sessionOrders)
          Container(
            key: Key('session-order-${order.code}'),
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        order.code,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        mainTime(order.createdAt),
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.outline,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    DesktopChip(order.statusLabel),
                    DesktopChip(order.paymentLabel),
                    if (order.deliveredAt != null)
                      DesktopChip('Giao lúc ${mainTime(order.deliveredAt!)}'),
                  ],
                ),
                const SizedBox(height: 4),
                for (final item in order.items)
                  Text(
                    '${item['quantity'] ?? '?'} × ${item['productName'] ?? 'Món'}',
                    style: const TextStyle(fontSize: 13),
                  ),
                if (order.fulfillmentMode != 'WholeOrder')
                  const Padding(
                    padding: EdgeInsets.only(top: 4),
                    child: Text(
                      'Phục vụ từng ly: chưa có trên Windows, dùng điện thoại.',
                      style: TextStyle(fontSize: 12, color: AppColors.outline),
                    ),
                  ),
                if (order.canDeliver || _canCancel(order))
                  Align(
                    alignment: Alignment.centerRight,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (_canCancel(order))
                          OutlinedButton.icon(
                            key: Key('cancel-${order.code}'),
                            onPressed: c.serving
                                ? null
                                : () => _cancel(context, order),
                            icon: const Icon(Icons.cancel_outlined),
                            label: const Text('Hủy đơn'),
                          ),
                        if (order.canDeliver)
                          FilledButton.icon(
                            key: Key('serve-${order.code}'),
                            onPressed: c.serving
                                ? null
                                : () => _serve(context, order),
                            icon: const Icon(Icons.local_cafe_outlined),
                            label: const Text('Giao món'),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Why the session can or cannot be ended yet, as the Backend answered, and the result of the last attempt. Only once the bill is paid.
class SessionCloseNote extends StatelessWidget {
  const SessionCloseNote({required this.controller, super.key});
  final DesktopCashierController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final eligibility = c.eligibility;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (c.closeProblem != null)
          DesktopBanner(
            message: c.closeProblem!,
            isError: true,
            onClose: c.dismissClose,
          ),
        if (c.closeNotice != null)
          DesktopBanner(message: c.closeNotice!, onClose: c.dismissClose),
        if (c.bill?.paid == true)
          if (eligibility == null)
            const Text(
              'Hệ thống chưa cho biết điều kiện đóng phiên nên chưa đóng được ở đây.',
              key: Key('close-unknown'),
              style: TextStyle(fontSize: 12, color: AppColors.outline),
            )
          else if (!eligibility.canClose)
            Text(
              eligibility.labels.join(' '),
              key: const Key('close-blocked'),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.onSurfaceVariant,
              ),
            ),
      ],
    );
  }
}

/// The button that ends the table's session; enabled only when the Backend's own answer says it can end.
class CloseSessionButton extends StatelessWidget {
  const CloseSessionButton({
    required this.controller,
    required this.table,
    super.key,
  });
  final DesktopCashierController controller;
  final MainDiningTable table;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    // Only a bill the Backend says is paid, or a session it says has nothing left to bill, and only when the Backend lets it end.
    final enabled =
        (c.bill?.paid == true &&
            c.eligibility?.canClose == true &&
            !c.closing &&
            !c.serving) ||
        c.canCloseWithoutBill(table);
    return OutlinedButton.icon(
      key: const Key('cashier-close-session'),
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.error,
        side: BorderSide(
          color: enabled ? AppColors.error : AppColors.outlineVariant,
        ),
      ),
      onPressed: enabled
          ? () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (dialogContext) => AlertDialog(
                  title: const Text('Kết thúc phiên phục vụ?'),
                  content: Text(
                    'Bàn ${table.code}. Chỉ kết thúc khi không còn tiền chưa thanh toán. Thao tác này không thu tiền và không xác nhận đã dọn bàn.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(dialogContext, false),
                      child: const Text('Quay lại'),
                    ),
                    FilledButton(
                      key: const Key('close-confirm'),
                      onPressed: () => Navigator.pop(dialogContext, true),
                      child: const Text('Kết thúc phiên'),
                    ),
                  ],
                ),
              );
              if (ok == true) await c.closeSession(table);
            }
          : null,
      icon: c.closing
          ? const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Icon(Icons.stop_circle_outlined),
      label: Text(c.closing ? 'Đang kiểm tra phiên…' : 'Đóng phiên'),
    );
  }
}
