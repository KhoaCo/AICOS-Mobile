import 'package:flutter/material.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/table_model.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/main_session_bill_repository.dart';
import '../repositories/main_table_detail_repository.dart';
import '../screens/session_bill_detail_screen.dart';
import '../widgets/billing/session_paid_invoice_preview.dart';

/// Pins navigation to the order's session; never substitutes today's active session.
Future<void> openOrderSessionBill(
  BuildContext context,
  MainOrder order,
  MainOperationsRepository source, {
  Future<void> Function(String orderId)? onViewOrder,
}) async {
  if (order.type != 'DineIn' ||
      order.sessionId == null ||
      order.tableId == null ||
      order.branchId == null) {
    throw const AuthenticationException(
      'Đơn chưa có phiên bàn hợp lệ. Không thanh toán riêng lượt gọi món.',
    );
  }
  final table = await source.table(order.tableId!, order.branchId!);
  final details = MainTableDetailRepository(source, table);
  final payments = MainSessionBillRepository(
    source,
    order.sessionId!,
    order.branchId!,
  );
  try {
    await details.refresh();
    if (!context.mounted) return;
    if (details.loadError != null) {
      throw AuthenticationException(details.loadError!);
    }
    if (details.sessionId != order.sessionId) {
      await payments.refresh();
      if (payments.bill?.paid != true) {
        throw const AuthenticationException(
          'Phiên của đơn đã kết thúc hoặc thay đổi. Không dùng hóa đơn của phiên mới.',
        );
      }
      final invoice = await payments.invoice();
      if (context.mounted) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (_) => FractionallySizedBox(
            heightFactor: .92,
            child: SessionPaidInvoicePreview(
              bill: invoice,
              cashierName: payments.cashierName,
            ),
          ),
        );
      }
      return;
    }
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => SessionBillDetailScreen(
          repository: details,
          payments: payments,
          canManageBill: source.identity.user?.canOperateCounter == true,
          staffName: source.identity.user?.fullName,
          canPreviewEstimate: () => details.sessionVerified,
          onViewOrder: onViewOrder == null
              ? null
              : (TableOrderRound round) async {
                  final id = details.orderIds[round.code];
                  if (id != null) await onViewOrder(id);
                },
        ),
      ),
    );
  } finally {
    payments.dispose();
    details.dispose();
  }
}
