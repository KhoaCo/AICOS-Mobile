import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_demo_panel.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/customer_tab_header.dart';
import '../../widgets/customer/customer_table_banner.dart';
import '../../widgets/customer/order_status_widgets.dart';
import '../../widgets/customer/product_thumb.dart';
import 'customer_order_detail_screen.dart';
import 'live_orders_section.dart';
import 'pickup/pickup_orders_section.dart';
import 'table_bill_pay_screen.dart';

/// Orders tab: "Đang xử lý" (the table's rounds, the running total and the session state) and "Lịch sử" (a signed-in
/// customer's past orders). The app has no payment: it only says to tell staff when the guest wants to pay.
class CustomerOrdersTab extends StatefulWidget {
  const CustomerOrdersTab({super.key});

  @override
  State<CustomerOrdersTab> createState() => _CustomerOrdersTabState();
}

class _CustomerOrdersTabState extends State<CustomerOrdersTab> {
  var _history = false;

  @override
  Widget build(BuildContext context) {
    final scope = CustomerScope.of(context);
    final hub = scope.hub;
    // The server is asked what it can do after the first frame: listen, so the tab turns on by itself when the answer comes.
    return ListenableBuilder(
      listenable: hub.context,
      builder: (context, _) => _content(context, scope, hub),
    );
  }

  Widget _content(BuildContext context, CustomerScope scope, CustomerHub hub) {
    if (!hub.repository.capabilities.orders) {
      return ListView(
        children: [
          CustomerTabHeader(title: 'Đơn hàng'),
          if (hub.pickup != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
              child: PickupOrdersSection(hub: hub),
            ),
          SizedBox(
            height: 320,
            child: CustomerEmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'Đơn hàng chưa khả dụng',
              message:
                  'Theo dõi đơn hàng chưa khả dụng ở bản này vì chưa đặt món được bằng ứng dụng.',
            ),
          ),
        ],
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([
        hub.orders,
        hub.context,
        hub.account,
        hub.live,
        hub.liveOrders,
      ]),
      builder: (context, _) {
        final session = hub.context.session;
        return CustomerContentBox(
          maxWidth: 760,
          child: RefreshIndicator(
            onRefresh: () async {
              await hub.context.refreshSession();
              await hub.orders.refresh();
              await hub.pickup?.refreshOrders(silent: true);
              await hub.liveOrders.refresh();
            },
            child: ListView(
              key: const PageStorageKey('customer-orders'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                CustomerTabHeader(
                  title: 'Đơn hàng',
                  showDemo: hub.isDemo,
                  trailing: hub.demo == null
                      ? null
                      : IconButton(
                          key: const ValueKey('open-demo-panel'),
                          tooltip: 'Bảng điều khiển Demo',
                          onPressed: () => showDemoPanel(context, hub),
                          icon: const Icon(Icons.science_outlined),
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      LiveOrdersSection(hub: hub),
                      if (hub.pickup != null) PickupOrdersSection(hub: hub),
                      SegmentedButton<bool>(
                        key: const ValueKey('orders-segments'),
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: false,
                            label: Text('Đang xử lý'),
                          ),
                          ButtonSegment(value: true, label: Text('Lịch sử')),
                        ],
                        selected: {_history},
                        onSelectionChanged: (s) =>
                            setState(() => _history = s.first),
                      ),
                      const SizedBox(height: 12),
                      if (_history)
                        _History(hub: hub, scope: scope)
                      else if (session == null)
                        SizedBox(
                          height: 320,
                          child: CustomerEmptyView(
                            icon: Icons.table_restaurant_outlined,
                            title: hub.orders.finishedOrders.isEmpty
                                ? 'Bạn chưa chọn bàn'
                                : 'Bàn đã thanh toán xong',
                            message: hub.orders.finishedOrders.isEmpty
                                ? 'Quét QR trên bàn để gọi món. Đơn của bàn sẽ hiện ở đây.'
                                : 'Đơn đã thanh toán nằm ở mục Lịch sử. Quét QR trên bàn để gọi món mới.',
                            actionLabel: 'Quét QR',
                            onAction: () => scope.goToTab(CustomerTab.scan),
                          ),
                        )
                      else
                        ..._active(context, hub, scope),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _active(
    BuildContext context,
    CustomerHub hub,
    CustomerScope scope,
  ) {
    final session = hub.context.session!;
    final bill = hub.orders.bill;
    final list = hub.orders.orders;
    if (hub.orders.ordersStatus == LoadStatus.error && list.isEmpty) {
      return [
        SizedBox(
          height: 260,
          child: CustomerErrorView(
            message: hub.orders.ordersError ?? 'Không tải được đơn.',
            onRetry: hub.orders.refresh,
          ),
        ),
      ];
    }
    if (hub.orders.ordersStatus == LoadStatus.loading && list.isEmpty) {
      return const [
        SizedBox(
          height: 200,
          child: CustomerLoadingView(label: 'Đang tải đơn…'),
        ),
      ];
    }
    final paid = bill?.paid ?? false;
    final canOrderMore = hub.orders.canOrderMore;
    // Orders that are paid for are done: they move to "Lịch sử", and only what is still open stays here.
    if (paid && list.isNotEmpty) {
      return [
        CustomerTableBanner(controller: hub.context),
        const SizedBox(height: 12),
        SizedBox(
          height: 260,
          child: CustomerEmptyView(
            key: const ValueKey('orders-all-paid'),
            icon: Icons.check_circle_outline,
            title: 'Không còn đơn đang xử lý',
            message:
                'Các đơn của bạn ở bàn ${session.tableCode} đã thanh toán xong. Xem lại ở mục Lịch sử. '
                'Muốn gọi món mới, hãy quét lại mã QR trên bàn.',
            actionLabel: 'Xem Lịch sử',
            onAction: () => setState(() => _history = true),
          ),
        ),
      ];
    }
    return [
      CustomerTableBanner(controller: hub.context),
      _LiveChip(status: hub.live.value),
      const SizedBox(height: 12),
      if (list.isEmpty)
        SizedBox(
          height: 240,
          child: CustomerEmptyView(
            icon: Icons.receipt_long_outlined,
            title: 'Chưa có đơn nào',
            message: hub.context.canOrder
                ? 'Chọn món ở Menu và đặt món để đơn xuất hiện ở đây.'
                : 'Phiên bàn hiện không nhận món.',
            actionLabel: hub.context.canOrder ? 'Mở Menu' : null,
            onAction: hub.context.canOrder
                ? () => scope.goToTab(CustomerTab.menu)
                : null,
          ),
        )
      else ...[
        if (hub.orders.ordersStatus == LoadStatus.error)
          _StaleNotice(onRetry: hub.orders.refresh),
        for (final order in list)
          _OrderCard(
            hub: hub,
            order: order,
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) =>
                    CustomerOrderDetailScreen(hub: hub, orderId: order.id),
              ),
            ),
          ),
        const SizedBox(height: 4),
        _Summary(
          total: bill?.total ?? 0,
          discount: bill?.discount ?? 0,
          count: list.length,
          sessionLabel: switch (session.status) {
            TableSessionStatus.open => 'Phiên đang mở',
            TableSessionStatus.paid => 'Đã thanh toán',
            TableSessionStatus.closed => 'Phiên đã đóng',
          },
          paid: paid,
        ),
        if (hub.tableBill != null &&
            !paid &&
            session.status == TableSessionStatus.open &&
            (bill?.total ?? 0) > 0)
          TableBillPayCard(hub: hub),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          key: const ValueKey('bill-add-more'),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
          ),
          onPressed: canOrderMore
              ? () => scope.goToTab(CustomerTab.menu)
              : null,
          icon: const Icon(Icons.add),
          label: const Text('Gọi thêm món'),
        ),
        if (!canOrderMore)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              paid
                  ? 'Bàn đã thanh toán, không gọi thêm được.'
                  : 'Phiên bàn hiện không nhận thêm món.',
              key: const ValueKey('bill-blocked'),
              style: const TextStyle(color: AppColors.outline, fontSize: 12),
            ),
          ),
      ],
    ];
  }
}

/// Tells the guest whether the orders follow the kitchen by themselves; nothing is shown when there is nothing to follow (Demo).
class _LiveChip extends StatelessWidget {
  const _LiveChip({required this.status});
  final LiveStatus status;

  @override
  Widget build(BuildContext context) {
    if (status == LiveStatus.off) return const SizedBox.shrink();
    final (label, color) = switch (status) {
      LiveStatus.live => (
        'Trạng thái đơn tự cập nhật',
        const Color(0xFF2E7D32),
      ),
      LiveStatus.polling => (
        'Mất kết nối trực tiếp, đang tự làm mới mỗi vài giây',
        const Color(0xFFB26A00),
      ),
      _ => ('Đang kết nối cập nhật trực tiếp…', AppColors.outline),
    };
    return Padding(
      key: const ValueKey('orders-live-status'),
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(label, style: TextStyle(color: color, fontSize: 12)),
          ),
        ],
      ),
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({
    required this.total,
    required this.count,
    required this.sessionLabel,
    required this.paid,
    this.discount = 0,
  });
  final int total, count, discount;
  final String sessionLabel;
  final bool paid;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('bill-card'),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.outlineVariant),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          children: [
            const Text(
              'Tạm tính',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              formatVnd(total),
              key: const ValueKey('bill-total'),
              style: const TextStyle(
                color: AppColors.primary,
                fontFamily: 'SpaceGrotesk',
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
          ],
        ),
        if (discount > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Đã trừ voucher -${formatVnd(discount)} (tiền món ${formatVnd(total + discount)})',
              key: const ValueKey('bill-discount'),
              style: const TextStyle(color: AppColors.primary, fontSize: 12),
            ),
          ),
        Text(
          '$count lượt gọi món · $sessionLabel',
          style: const TextStyle(color: AppColors.outline, fontSize: 12),
        ),
        const SizedBox(height: 10),
        Container(
          key: paid
              ? const ValueKey('payment-paid')
              : const ValueKey('pay-note'),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: paid
                ? AppColors.tertiaryFixed
                : AppColors.secondaryFixed.withValues(alpha: .6),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                paid ? Icons.verified_outlined : Icons.info_outline,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  paid
                      ? 'Thu ngân đã xác nhận thanh toán cho cả bàn. Cảm ơn bạn!'
                      : 'Khi muốn thanh toán, vui lòng báo nhân viên tại quán. Thu ngân sẽ thanh toán cho cả bàn tại quầy.',
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _History extends StatelessWidget {
  const _History({required this.hub, required this.scope});
  final CustomerHub hub;
  final CustomerScope scope;

  @override
  Widget build(BuildContext context) {
    // The orders of this table that are paid for: a guest has no account history, but still sees what it paid at the table.
    // Tables this phone already left once they were paid are kept here too.
    final tablePaid = [
      if (hub.context.session != null && (hub.orders.bill?.paid ?? false))
        ...hub.orders.orders,
      ...hub.orders.finishedOrders,
    ];
    final paidHere = [
      for (final order in tablePaid)
        _OrderCard(
          hub: hub,
          order: order,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) =>
                  CustomerOrderDetailScreen(hub: hub, orderId: order.id),
            ),
          ),
        ),
    ];
    final shown = {for (final order in tablePaid) order.code};
    if (!hub.context.isCustomer) {
      if (paidHere.isNotEmpty) return Column(children: paidHere);
      return SizedBox(
        height: 320,
        child: CustomerEmptyView(
          icon: Icons.history,
          title: 'Đăng nhập để xem lịch sử',
          message: 'Khách vãng lai không có lịch sử mua hàng.',
          actionLabel: 'Đến tab Cá nhân',
          onAction: () => scope.goToTab(CustomerTab.profile),
        ),
      );
    }
    final account = hub.account;
    if (account.status == LoadStatus.error) {
      if (paidHere.isNotEmpty) return Column(children: paidHere);
      return SizedBox(
        height: 260,
        child: CustomerErrorView(
          message: account.error ?? 'Không tải được lịch sử.',
          onRetry: account.load,
        ),
      );
    }
    if (account.status != LoadStatus.ready) {
      if (paidHere.isNotEmpty) return Column(children: paidHere);
      return const SizedBox(height: 200, child: CustomerLoadingView());
    }
    final history = [
      for (final order in account.history)
        if (!shown.contains(order.code)) order,
    ];
    if (history.isEmpty) {
      if (paidHere.isNotEmpty) return Column(children: paidHere);
      return const SizedBox(
        height: 240,
        child: CustomerEmptyView(
          icon: Icons.history,
          title: 'Chưa có đơn nào',
          message: 'Các đơn bạn đã đặt sẽ hiện ở đây.',
        ),
      );
    }
    return Column(
      children: [
        ...paidHere,
        for (final order in history)
          Card(
            elevation: 0,
            color: Colors.white,
            child: ListTile(
              minVerticalPadding: 10,
              leading: const Icon(
                Icons.receipt_long_outlined,
                color: AppColors.primary,
              ),
              title: Text(
                '${order.code} · ${order.branchName}',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text('${mainTime(order.date)}\n${order.summary}'),
              isThreeLine: true,
              trailing: Text(
                formatVnd(order.total),
                style: const TextStyle(
                  fontFamily: 'SpaceGrotesk',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StaleNotice extends StatelessWidget {
  const _StaleNotice({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 8),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.secondaryFixed,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        const Icon(Icons.cloud_off_outlined, size: 18),
        const SizedBox(width: 8),
        const Expanded(
          child: Text(
            'Chưa cập nhật được, đang hiển thị dữ liệu gần nhất.',
            style: TextStyle(fontSize: 12),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    ),
  );
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.hub,
    required this.order,
    required this.onTap,
  });
  final CustomerHub hub;
  final GuestOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final products = [
      for (final line in order.lines) ?hub.catalog.productById(line.productId),
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: ValueKey('order-${order.id}'),
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.surfaceContainerHighest),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    Text(
                      '${order.code} · Lượt ${order.round}',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    OrderStatusChip(status: order.status),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  hourMinute(order.createdAt),
                  style: const TextStyle(
                    color: AppColors.outline,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (final product in products.take(3))
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ProductThumb(
                          product: product,
                          size: 40,
                          radius: 10,
                        ),
                      ),
                    Expanded(
                      child: Text(
                        '${order.itemCount} món · ${formatVnd(order.total)}',
                        textAlign: TextAlign.end,
                        style: const TextStyle(
                          color: AppColors.primary,
                          fontFamily: 'SpaceGrotesk',
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
