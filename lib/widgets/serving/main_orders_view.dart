import 'package:flutter/material.dart';

import '../../models/main_identity.dart';
import '../../models/main_operations.dart';
import 'main_order_card.dart';
import 'main_kitchen_ticket_card.dart';

class MainOrdersView extends StatelessWidget {
  const MainOrdersView({
    required this.orders,
    required this.kitchen,
    required this.user,
    required this.onView,
    required this.onFilter,
    required this.onMore,
    required this.onKitchenStatus,
    required this.canLoadMore,
    this.type,
    this.onStickers,
    this.ordersError,
    this.kitchenError,
    this.onRetry,
    this.busy = false,
    super.key,
  });
  final List<MainOrder> orders;
  final List<MainKitchenTicket> kitchen;
  final MainIdentity user;
  final String? type;
  final bool canLoadMore;
  final ValueChanged<MainOrder> onView;
  final ValueChanged<String?> onFilter;
  final VoidCallback onMore;
  final void Function(MainKitchenTicket, String) onKitchenStatus;
  final ValueChanged<MainKitchenTicket>? onStickers;
  final String? ordersError, kitchenError;
  final VoidCallback? onRetry;
  final bool busy;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 2,
    child: Column(
      children: [
        const TabBar(
          tabs: [
            Tab(text: 'Đơn hàng'),
            Tab(text: 'Quầy Bar'),
          ],
        ),
        Expanded(
          child: TabBarView(
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final option in const <String?, String>{
                        null: 'Tất cả',
                        'DineIn': 'Tại bàn',
                        'Takeaway': 'Mang về',
                      }.entries)
                        ChoiceChip(
                          label: Text(option.value),
                          selected: type == option.key,
                          onSelected: (_) => onFilter(option.key),
                        ),
                    ],
                  ),
                  if (ordersError case final message?) ...[
                    Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : onRetry,
                      child: const Text('Thử tải lại đơn'),
                    ),
                  ],
                  if (orders.isEmpty && ordersError == null)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text('Chưa có đơn hàng phù hợp.'),
                    ),
                  for (final order in orders)
                    MainOrderCard(order: order, onView: () => onView(order)),
                  if (canLoadMore)
                    TextButton(
                      onPressed: busy || ordersError != null ? null : onMore,
                      child: const Text('Tải thêm đơn'),
                    ),
                ],
              ),
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (kitchenError case final message?) ...[
                    Text(
                      message,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    TextButton(
                      onPressed: busy ? null : onRetry,
                      child: const Text('Thử tải lại Quầy Bar'),
                    ),
                  ],
                  if (kitchen.isEmpty && kitchenError == null)
                    const Text('Chưa có phiếu pha chế trong hàng đợi.'),
                  for (final ticket in kitchen)
                    MainKitchenTicketCard(
                      ticket: ticket,
                      canPrepare:
                          user.canPrepare && kitchenError == null && !busy,
                      onStatus: (status) => onKitchenStatus(ticket, status),
                      onStickers: onStickers == null
                          ? null
                          : () => onStickers!(ticket),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
