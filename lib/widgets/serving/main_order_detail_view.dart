import 'package:flutter/material.dart';
import '../../models/main_operations.dart';
import '../../models/main_settlement.dart';
import '../../models/main_cash_payment.dart';
import '../billing/main_payment_history.dart';
import '../create_order/customization_options.dart';
import 'main_order_information_card.dart';

class MainOrderDetailView extends StatelessWidget {
  const MainOrderDetailView({
    required this.order,
    required this.payments,
    required this.busy,
    required this.error,
    required this.onDeliver,
    this.settlement,
    this.settlementError,
    this.onCash,
    this.cashPending = false,
    this.cashReceipt,
    super.key,
  });
  final MainOrder? order;
  final List<JsonObject> payments;
  final MainSettlement? settlement;
  final String? settlementError;
  final bool busy;
  final String? error;
  final VoidCallback? onDeliver;
  final VoidCallback? onCash;
  final bool cashPending;
  final MainCashReceipt? cashReceipt;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      if (busy) const LinearProgressIndicator(),
      if (error != null)
        Text(
          error!,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      if (order case final current?) ...[
        MainOrderInformationCard(order: current),
        for (final item in current.items)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${item['quantity']} × ${item['productName']}'),
                  for (final option in jsonObjects(item['options'] ?? []))
                    Text('${option['groupName']}: ${option['name']}'),
                  if (item['note'] != null) Text('Ghi chú: ${item['note']}'),
                  Text(formatOrderMoney(money(item['totalPrice']))),
                ],
              ),
            ),
          ),
        ListTile(
          title: const Text('Tổng tiền từ Backend'),
          trailing: Text(formatOrderMoney(current.amount)),
        ),
        if (onDeliver != null)
          FilledButton.icon(
            onPressed: busy ? null : onDeliver,
            icon: const Icon(Icons.room_service_outlined),
            label: const Text('Xác nhận đã giao món'),
          ),
        const Divider(),
        MainPaymentHistory(
          payments: payments,
          settlement: settlement,
          settlementError: settlementError,
          onCash: busy ? null : onCash,
          cashPending: cashPending,
          cashReceipt: cashReceipt,
        ),
      ],
    ],
  );
}
