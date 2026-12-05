import 'package:flutter/material.dart';

import '../../desktop/desktop_cashier_controller.dart';
import '../../models/main_operations.dart';

/// Opens the ordering section for [table]. A cart with lines for another table is only dropped after the cashier agrees; an order that
/// has no answer yet cannot be moved to another table at all.
Future<void> startOrderFlow(
  BuildContext context,
  DesktopCashierController c,
  MainDiningTable table,
) async {
  if (c.startOrder(table)) return;
  final order = c.order;
  if (order.pendingFor(table) != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Bàn ${table.code} còn đơn chưa xác minh. Kiểm tra bill của bàn và xử lý yêu cầu đó trước khi gọi món mới.',
        ),
      ),
    );
    return;
  }
  if (order.locked) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          order.takeaway
              ? 'Đơn mang về đang chờ xác minh. Xử lý xong rồi mới gọi cho bàn.'
              : 'Đơn của bàn ${order.table?.code ?? ''} đang chờ xác minh. Xử lý xong rồi mới gọi cho bàn khác.',
        ),
      ),
    );
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Đổi bàn gọi món?'),
      content: Text(
        order.takeaway
            ? 'Giỏ đang có món của đơn mang về. Gọi cho bàn ${table.code} sẽ xóa giỏ hiện tại.'
            : 'Giỏ đang có món cho bàn ${order.table?.code ?? ''}. Gọi cho bàn ${table.code} sẽ xóa giỏ hiện tại.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Giữ giỏ'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: const Text('Xóa giỏ, đổi bàn'),
        ),
      ],
    ),
  );
  if (ok == true) {
    order.clearCart();
    c.startOrder(table);
  }
}

/// Opens the sales page for a takeaway order ([atCounter]: a counter order). A cart with lines for a
/// table is only dropped after the cashier agrees; a takeaway order that has no answer yet blocks starting another.
Future<void> startTakeawayFlow(
  BuildContext context,
  DesktopCashierController c, {
  bool atCounter = false,
}) async {
  if (c.startTakeawayOrder(atCounter: atCounter)) return;
  final order = c.order;
  if (order.pendingForTakeaway() != null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Còn một đơn mang về chưa xác minh. Xử lý yêu cầu đó (ở khung đỏ phía trên) trước khi tạo đơn mới.',
        ),
      ),
    );
    return;
  }
  if (order.locked) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đơn của bàn ${order.table?.code ?? ''} đang chờ xác minh. Xử lý xong rồi mới tạo đơn mang về.',
        ),
      ),
    );
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text('Chuyển sang ${atCounter ? 'đơn tại quầy' : 'đơn mang về'}?'),
      content: Text(
        'Giỏ đang có món cho bàn ${order.table?.code ?? ''}. Tạo ${atCounter ? 'đơn tại quầy' : 'đơn mang về'} sẽ xóa giỏ hiện tại.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: const Text('Giữ giỏ'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(
            'Xóa giỏ, tạo ${atCounter ? 'đơn tại quầy' : 'đơn mang về'}',
          ),
        ),
      ],
    ),
  );
  if (ok == true) {
    order.clearCart();
    c.startTakeawayOrder(atCounter: atCounter);
  }
}
