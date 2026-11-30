import 'package:flutter/material.dart';

import '../../../controllers/customer/customer_context_controller.dart';
import '../../../controllers/customer/customer_hub.dart';
import '../../../models/customer/pickup_models.dart';
import '../../../theme/app_theme.dart';
import '../../../utils/display_formatters.dart';
import '../../../widgets/customer/customer_login_sheet.dart';
import '../../../widgets/customer/customer_state_views.dart';
import 'pickup_order_screen.dart';
import 'pickup_screens.dart';

/// The "Đặt trước / Mang về" group of the Orders tab: the customer's pickup orders, apart from the table orders.
class PickupOrdersSection extends StatelessWidget {
  const PickupOrdersSection({required this.hub, super.key});
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) {
    final pickup = hub.pickup;
    if (pickup == null) return const SizedBox.shrink();
    return ListenableBuilder(
      listenable: Listenable.merge([pickup, hub.context]),
      builder: (context, _) {
        final active = pickup.activeOrders;
        return Container(
          key: const ValueKey('pickup-section'),
          margin: const EdgeInsets.only(bottom: 14),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: AppColors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.shopping_bag_outlined,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 8),
                  const Expanded(
                    child: Text(
                      'Đặt trước / Mang về',
                      maxLines: 2,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                  ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  key: const ValueKey('pickup-section-new'),
                  onPressed: () => openPickupFlow(context, hub),
                  child: const Text('Đặt trước'),
                ),
              ),
              if (!pickup.signedIn)
                _Prompt(
                  text:
                      'Đăng nhập để xem các đơn đặt trước của bạn và đặt trước đến chi nhánh lấy món.',
                  action: 'Đăng nhập',
                  onTap: () => showCustomerLogin(context, hub),
                )
              else if (pickup.ordersStatus == LoadStatus.loading &&
                  pickup.orders.isEmpty)
                const SizedBox(
                  height: 72,
                  child: CustomerLoadingView(label: 'Đang tải đơn đặt trước…'),
                )
              else if (pickup.ordersStatus == LoadStatus.error &&
                  pickup.orders.isEmpty)
                _Prompt(
                  text: pickup.ordersError ?? 'Không tải được đơn đặt trước.',
                  action: 'Thử lại',
                  onTap: pickup.refreshOrders,
                  error: true,
                )
              else ...[
                if (pickup.ordersStatus == LoadStatus.error)
                  _Prompt(
                    text:
                        '${pickup.ordersError ?? 'Không cập nhật được.'} Đang hiện dữ liệu đã tải trước đó.',
                    action: 'Thử lại',
                    onTap: pickup.refreshOrders,
                    error: true,
                  ),
                if (active.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Chưa có đơn đặt trước đang xử lý.',
                      key: ValueKey('pickup-section-empty'),
                      style: TextStyle(color: AppColors.onSurfaceVariant),
                    ),
                  )
                else
                  for (final order in active)
                    PickupOrderCard(hub: hub, order: order),
                if (pickup.pastOrders.isNotEmpty)
                  TextButton(
                    key: const ValueKey('pickup-section-history'),
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PickupOrdersScreen(hub: hub),
                      ),
                    ),
                    child: Text(
                      'Xem đơn đã đóng (${pickup.pastOrders.length})',
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Prompt extends StatelessWidget {
  const _Prompt({
    required this.text,
    required this.action,
    required this.onTap,
    this.error = false,
  });
  final String text, action;
  final VoidCallback onTap;
  final bool error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          text,
          style: TextStyle(
            color: error ? AppColors.error : AppColors.onSurfaceVariant,
            height: 1.35,
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: onTap, child: Text(action)),
        ),
      ],
    ),
  );
}

class PickupOrderCard extends StatelessWidget {
  const PickupOrderCard({required this.hub, required this.order, super.key});
  final CustomerHub hub;
  final PickupOrder order;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        key: ValueKey('pickup-card-${order.id}'),
        borderRadius: BorderRadius.circular(14),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => PickupOrderScreen(hub: hub, orderId: order.id),
          ),
        ),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.surfaceContainerHighest),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      order.code,
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  Text(
                    formatVnd(order.total),
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                '${hub.pickup!.branchLabel(order)} · lấy lúc ${hourMinute(order.slotStart)} ${order.slotStart.day.toString().padLeft(2, '0')}/${order.slotStart.month.toString().padLeft(2, '0')}',
                style: const TextStyle(
                  color: AppColors.onSurfaceVariant,
                  fontSize: 13,
                ),
              ),
              Text(
                order.lines.isEmpty
                    ? '${order.itemCount} món'
                    : order.lines
                          .take(3)
                          .map((l) => '${l.quantity}× ${l.name}')
                          .join(', '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: AppColors.outline, fontSize: 12),
              ),
              const SizedBox(height: 8),
              PickupStatusRows(order: order),
            ],
          ),
        ),
      ),
    ),
  );
}

/// All pickup orders, including closed ones.
class PickupOrdersScreen extends StatelessWidget {
  const PickupOrdersScreen({required this.hub, super.key});
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) {
    final pickup = hub.pickup!;
    return ListenableBuilder(
      listenable: pickup,
      builder: (context, _) => Scaffold(
        appBar: AppBar(title: const Text('Đơn đặt trước')),
        body: SafeArea(
          child: CustomerContentBox(
            maxWidth: 640,
            child: RefreshIndicator(
              onRefresh: pickup.refreshOrders,
              child: pickup.orders.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(
                          height: 300,
                          child: CustomerEmptyView(
                            icon: Icons.receipt_long_outlined,
                            title: 'Chưa có đơn đặt trước',
                            message: 'Các đơn bạn đặt trước sẽ hiện ở đây.',
                          ),
                        ),
                      ],
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        for (final order in pickup.orders)
                          PickupOrderCard(hub: hub, order: order),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );
  }
}
