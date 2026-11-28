import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../controllers/customer/customer_notification_controller.dart';
import '../../models/customer/customer_models.dart';
import '../../theme/app_theme.dart';
import '../../utils/display_formatters.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/customer_tab_header.dart';
import 'customer_notification_detail_screen.dart';
import 'customer_notification_expired_screen.dart';
import 'customer_order_detail_screen.dart';

/// Notifications for the current table session and customer account, plus public promos. Order notifications of another
/// or closed session never leak here; their deep links end on a safe "no longer available" screen.
class CustomerNotificationsTab extends StatelessWidget {
  const CustomerNotificationsTab({super.key});

  Future<void> _open(
    BuildContext context,
    CustomerScope scope,
    CustomerNotification note,
  ) async {
    final hub = scope.hub;
    hub.notifications.markRead(note.id);
    final target = hub.notifications.resolve(note);
    switch (target.kind) {
      case NotificationTargetKind.order:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                CustomerOrderDetailScreen(hub: hub, orderId: target.order!.id),
          ),
        );
      case NotificationTargetKind.history:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) =>
                CustomerNotificationDetailScreen(hub: hub, note: note),
          ),
        );
      case NotificationTargetKind.promo:
        scope.goToTab(
          note.customerId != null ? CustomerTab.profile : CustomerTab.menu,
        );
      case NotificationTargetKind.expired:
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CustomerNotificationExpiredScreen(
              reason: target.reason ?? 'Thông báo không còn hiệu lực.',
              onGoOrders: () => scope.goToTab(CustomerTab.orders),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = CustomerScope.of(context);
    final hub = scope.hub;
    // What the server can do is only known after the first answer: follow the context, so the tab never stays on "chưa khả dụng".
    return ListenableBuilder(
      listenable: hub.context,
      builder: (context, _) => _content(context, scope, hub),
    );
  }

  Widget _content(BuildContext context, CustomerScope scope, CustomerHub hub) {
    if (!hub.repository.capabilities.notifications) {
      return Column(
        children: [
          CustomerTabHeader(title: 'Thông báo'),
          Expanded(
            child: CustomerEmptyView(
              icon: Icons.notifications_off_outlined,
              title: 'Thông báo chưa khả dụng',
              message: 'Thông báo cho khách chưa khả dụng ở bản này.',
            ),
          ),
        ],
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([hub.notifications, hub.context]),
      builder: (context, _) {
        final notes = hub.notifications;
        final unread = notes.unreadCount;
        final items = notes.items;
        // One scrolling page so header and filters never squeeze the list on short screens or with large text.
        return CustomerContentBox(
          maxWidth: 760,
          child: RefreshIndicator(
            onRefresh: notes.load,
            child: ListView(
              key: const PageStorageKey('customer-notifications'),
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                CustomerTabHeader(
                  title: 'Thông báo',
                  showDemo: hub.isDemo,
                  subtitle: unread == 0 ? 'Bạn đã đọc hết' : '$unread chưa đọc',
                  trailing: TextButton.icon(
                    key: const ValueKey('notifications-read-all'),
                    onPressed: unread == 0 ? null : notes.markAllRead,
                    icon: const Icon(Icons.done_all, size: 18),
                    label: const Text('Đọc tất cả'),
                  ),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      for (final (filter, label) in const [
                        (NotificationFilter.all, 'Tất cả'),
                        (NotificationFilter.order, 'Đơn hàng'),
                        (NotificationFilter.promo, 'Ưu đãi'),
                      ])
                        if (hub.isDemo || filter != NotificationFilter.promo)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              key: ValueKey(
                                'notification-filter-${filter.name}',
                              ),
                              label: Text(label),
                              selected: notes.filter == filter,
                              onSelected: (_) => notes.setFilter(filter),
                            ),
                          ),
                    ],
                  ),
                ),
                if (notes.actionError != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Text(
                      notes.actionError!,
                      key: const ValueKey('notifications-action-error'),
                      style: const TextStyle(
                        color: AppColors.error,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (!hub.context.isCustomer)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        hub.isDemo
                            ? 'Bạn đang là khách: chỉ thấy ưu đãi chung và thông báo của bàn hiện tại. '
                                  'Đăng nhập ở tab Cá nhân để nhận ưu đãi riêng.'
                            : 'Bạn đang là khách: thông báo của bàn chỉ lưu trên máy này và mất khi đóng ứng dụng. '
                                  'Đăng nhập ở tab Cá nhân để có hộp thư lưu lâu dài.',
                        key: const ValueKey('notifications-guest-note'),
                        style: const TextStyle(fontSize: 12, height: 1.4),
                      ),
                    ),
                  ),
                const SizedBox(height: 8),
                ..._body(context, scope, hub, items),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _body(
    BuildContext context,
    CustomerScope scope,
    CustomerHub hub,
    List<CustomerNotification> items,
  ) {
    final notes = hub.notifications;
    if (notes.status == LoadStatus.error && items.isEmpty) {
      return [
        SizedBox(
          height: 300,
          child: CustomerErrorView(
            message: notes.error ?? 'Không tải được thông báo.',
            onRetry: notes.load,
          ),
        ),
      ];
    }
    if (notes.status != LoadStatus.ready && items.isEmpty) {
      return const [
        SizedBox(
          height: 240,
          child: CustomerLoadingView(label: 'Đang tải thông báo…'),
        ),
      ];
    }
    if (items.isEmpty) {
      return const [
        SizedBox(
          height: 320,
          child: CustomerEmptyView(
            icon: Icons.notifications_none,
            title: 'Chưa có thông báo',
            message: 'Thông báo về đơn của bàn sẽ hiện ở đây.',
          ),
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(
          children: [
            for (final note in items)
              _NotificationTile(
                note: note,
                onTap: () => _open(context, scope, note),
              ),
          ],
        ),
      ),
    ];
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile({required this.note, required this.onTap});
  final CustomerNotification note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final order = note.kind == CustomerNotificationKind.order;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Semantics(
        button: true,
        label:
            '${note.isRead ? '' : 'Chưa đọc. '}${note.title}. ${note.message}',
        excludeSemantics: true,
        child: Material(
          color: note.isRead
              ? Colors.white
              : AppColors.primaryFixed.withValues(alpha: .45),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            key: ValueKey('notification-${note.id}'),
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.surfaceContainerHighest),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    order
                        ? Icons.receipt_long_outlined
                        : Icons.local_offer_outlined,
                    color: order ? AppColors.primary : AppColors.secondary,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          note.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: note.isRead
                                ? FontWeight.w600
                                : FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          note.message,
                          style: const TextStyle(
                            color: AppColors.onSurfaceVariant,
                            fontSize: 12,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          mainTime(note.createdAt),
                          style: const TextStyle(
                            color: AppColors.outline,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!note.isRead)
                    Container(
                      key: ValueKey('unread-${note.id}'),
                      width: 10,
                      height: 10,
                      margin: const EdgeInsets.only(left: 8, top: 4),
                      decoration: const BoxDecoration(
                        color: AppColors.error,
                        shape: BoxShape.circle,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
