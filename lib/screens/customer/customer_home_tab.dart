import 'package:flutter/material.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../controllers/customer/customer_notification_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/aicos_logo.dart';
import '../../widgets/customer/branch_picker_sheet.dart';
import '../../widgets/customer/customer_cart_bar.dart';
import '../../widgets/customer/customer_info_sheets.dart';
import '../../widgets/customer/customer_product_card.dart';
import '../../widgets/customer/customer_product_flow.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/customer_table_banner.dart';
import 'indoor_map_screen.dart';
import 'pickup/pickup_screens.dart';

/// Home: logo + branch + bell/cart, hero, "Quét QR tại bàn" (or the current table), utilities and featured drinks.
/// Public — no QR or login needed.
class CustomerHomeTab extends StatelessWidget {
  const CustomerHomeTab({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = CustomerScope.of(context);
    final hub = scope.hub;
    return ListenableBuilder(
      listenable: Listenable.merge([
        hub.context,
        hub.catalog,
        hub.notifications,
        hub.orders,
      ]),
      builder: (context, _) {
        final ctx = hub.context;
        final caps = hub.repository.capabilities;
        if (ctx.status == LoadStatus.error && ctx.branch == null) {
          return CustomerErrorView(
            message: ctx.error ?? 'Không tải được dữ liệu.',
            onRetry: hub.reload,
          );
        }
        if (ctx.branch == null) return const CustomerLoadingView();
        return CustomerContentBox(
          maxWidth: 760,
          child: ListView(
            key: const PageStorageKey('customer-home'),
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _Header(hub: hub, scope: scope),
              const SizedBox(height: 14),
              _Hero(onExplore: () => scope.goToTab(CustomerTab.menu)),
              const SizedBox(height: 14),
              if (!caps.scan) ...[
                const _OrderingUnavailableCard(),
                if (hub.pickup != null) ...[
                  const SizedBox(height: 10),
                  _PickupCard(onTap: () => openPickupFlow(context, hub)),
                ],
              ] else if (ctx.session != null) ...[
                CustomerTableBanner(
                  controller: ctx,
                  onMap: () => openIndoorMap(context, hub),
                ),
                if (hub.pickup != null) ...[
                  const SizedBox(height: 10),
                  _PickupCard(onTap: () => openPickupFlow(context, hub)),
                ],
              ] else if (hub.pickup != null)
                // Two ways to order, side by side: at the table, or take it away.
                _OrderModes(
                  onScan: () => scope.goToTab(CustomerTab.scan),
                  onPickup: () => openPickupFlow(context, hub),
                )
              else
                _ScanCard(onTap: () => scope.goToTab(CustomerTab.scan)),
              const SizedBox(height: 18),
              const _Title('Tiện ích'),
              const SizedBox(height: 10),
              _Utilities(hub: hub, scope: scope),
              if (caps.browse && hub.catalog.featured.isNotEmpty) ...[
                const SizedBox(height: 18),
                _Title(
                  'Món nổi bật',
                  action: 'Xem tất cả',
                  onAction: () => scope.goToTab(CustomerTab.menu),
                ),
                const SizedBox(height: 10),
                _Featured(hub: hub),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.hub, required this.scope});
  final CustomerHub hub;
  final CustomerScope scope;

  @override
  Widget build(BuildContext context) {
    final ctx = hub.context;
    final unread = hub.notifications.unreadCount;
    final cart = hub.orders.cartCount;
    final name = ctx.identity?.displayName;
    return Row(
      children: [
        const AicosLogo(width: 56, background: AppColors.surface),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    name == null ? 'Xin chào, Khách' : 'Xin chào, $name',
                    style: const TextStyle(
                      color: AppColors.primary,
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  if (hub.isDemo) const DemoBadge(),
                ],
              ),
              InkWell(
                key: const ValueKey('branch-chip'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => showBranchPicker(context, ctx),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        size: 16,
                        color: AppColors.secondary,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          ctx.brand == null || ctx.brands.length < 2
                              ? ctx.branch!.name
                              : '${ctx.brand!.name} · ${ctx.branch!.name}',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(Icons.arrow_drop_down, size: 22),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        if (hub.repository.capabilities.notifications)
          IconButton(
            key: const ValueKey('home-bell'),
            tooltip: unread == 0 ? 'Thông báo' : 'Thông báo, $unread chưa đọc',
            onPressed: () => scope.goToTab(CustomerTab.notifications),
            // The bell is the only way into the notifications now, so it carries the number of unread ones.
            icon: Badge(
              isLabelVisible: unread > 0,
              label: Text(unread > 99 ? '99+' : '$unread'),
              child: const Icon(Icons.notifications_outlined, size: 26),
            ),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          ),
        if (hub.repository.capabilities.cart)
          IconButton(
            key: const ValueKey('home-cart'),
            tooltip: cart == 0 ? 'Giỏ hàng' : 'Giỏ hàng, $cart món',
            onPressed: () => cart == 0
                ? scope.goToTab(CustomerTab.menu)
                : showCartSheet(context, hub),
            icon: Badge(
              isLabelVisible: cart > 0,
              label: Text('$cart'),
              child: const Icon(Icons.shopping_bag_outlined, size: 26),
            ),
            constraints: const BoxConstraints.tightFor(width: 48, height: 48),
          ),
      ],
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero({required this.onExplore});
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 14, 14, 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.primary, AppColors.primaryContainer],
      ),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Một chút cà phê,\nmột chút bình yên.',
                style: TextStyle(
                  color: AppColors.onPrimary,
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              const SizedBox(height: 10),
              FilledButton(
                key: const ValueKey('hero-menu'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondaryContainer,
                  foregroundColor: AppColors.onSecondaryContainer,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: onExplore,
                child: const Text('Khám phá menu →'),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Text('☕', style: TextStyle(fontSize: 52)),
      ],
    ),
  );
}

class _ScanCard extends StatelessWidget {
  const _ScanCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.secondaryFixed.withValues(alpha: .55),
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      key: const ValueKey('home-scan-card'),
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 72),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.secondaryContainer),
        ),
        child: const Row(
          children: [
            Icon(Icons.qr_code_scanner, size: 34, color: AppColors.primary),
            SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Quét QR tại bàn',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    'Để bắt đầu đặt món',
                    style: TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right),
          ],
        ),
      ),
    ),
  );
}

/// The two ways to order, side by side: at the table (scan the QR) or take it away (pre-order and pick up).
class _OrderModes extends StatelessWidget {
  const _OrderModes({required this.onScan, required this.onPickup});
  final VoidCallback onScan, onPickup;

  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: _ModeTile(
            key: const ValueKey('home-scan-card'),
            icon: Icons.qr_code_scanner,
            title: 'Tại bàn',
            subtitle: 'Quét QR để gọi món',
            filled: true,
            onTap: onScan,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _ModeTile(
            key: const ValueKey('home-pickup'),
            icon: Icons.shopping_bag_outlined,
            title: 'Mang đi',
            subtitle: 'Đặt trước, chọn giờ lấy',
            filled: false,
            onTap: onPickup,
          ),
        ),
      ],
    ),
  );
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.filled,
    required this.onTap,
    super.key,
  });
  final IconData icon;
  final String title, subtitle;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: filled
        ? AppColors.secondaryFixed.withValues(alpha: .55)
        : Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 96),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.secondaryContainer, width: 1.5),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 30, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                color: AppColors.primary,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              style: const TextStyle(
                color: AppColors.onSurfaceVariant,
                fontSize: 12.5,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Title extends StatelessWidget {
  const _Title(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          text,
          style: const TextStyle(
            color: AppColors.primary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      if (action != null)
        TextButton(
          key: const ValueKey('home-see-all'),
          onPressed: onAction,
          child: Text('$action ›'),
        ),
    ],
  );
}

class _Utilities extends StatelessWidget {
  const _Utilities({required this.hub, required this.scope});
  final CustomerHub hub;
  final CustomerScope scope;

  @override
  Widget build(BuildContext context) {
    final items = <(String, String, IconData, VoidCallback)>[
      (
        'util-map',
        'Bản đồ quán',
        Icons.map_outlined,
        () => hub.repository.capabilities.map
            ? openIndoorMap(context, hub)
            : showFeatureUnavailable(context, 'Bản đồ quán'),
      ),
      (
        'util-promo',
        'Ưu đãi',
        Icons.local_offer_outlined,
        () {
          if (!hub.repository.capabilities.notifications) {
            showFeatureUnavailable(context, 'Ưu đãi');
            return;
          }
          hub.notifications.setFilter(NotificationFilter.promo);
          scope.goToTab(CustomerTab.notifications);
        },
      ),
      (
        'util-branch',
        'Chi nhánh',
        Icons.storefront_outlined,
        () => showBranchInfoSheet(
          context,
          hub.context.branch!,
          hub.context.session,
        ),
      ),
      (
        'util-support',
        'Hỗ trợ',
        Icons.support_agent,
        () => showSupportSheet(context, hub.context.branch),
      ),
    ];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (key, label, icon, onTap) in items)
          Expanded(
            child: InkWell(
              key: ValueKey(key),
              borderRadius: BorderRadius.circular(14),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: AppColors.secondaryFixed,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(icon, color: AppColors.primary),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Featured extends StatelessWidget {
  const _Featured({required this.hub});
  final CustomerHub hub;

  @override
  Widget build(BuildContext context) {
    final catalog = hub.catalog;
    if (catalog.status == LoadStatus.error) {
      return CustomerErrorView(
        message: catalog.error ?? 'Không tải được thực đơn.',
        onRetry: catalog.load,
      );
    }
    if (catalog.status == LoadStatus.loading) {
      return const SizedBox(height: 120, child: CustomerLoadingView());
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final product in catalog.featured)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: SizedBox(
                  width: 160,
                  child: CustomerFeaturedCard(
                    product: product,
                    onOpen: () => openProductSheet(context, hub, product),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Entry of the pre-order: choose a branch and a pickup time from anywhere, no table QR needed.
class _PickupCard extends StatelessWidget {
  const _PickupCard({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      key: const ValueKey('home-pickup'),
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.secondaryContainer, width: 1.5),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.shopping_bag_outlined,
              color: AppColors.secondary,
              size: 28,
            ),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Đặt trước đến lấy',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Chọn giờ, đến quán nhận món. Không cần quét QR.',
                    style: TextStyle(
                      color: AppColors.onSurfaceVariant,
                      fontSize: 12.5,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.chevron_right),
          ],
        ),
      ),
    ),
  );
}

/// Real-Backend R1: ordering by QR is not wired, so Home says so instead of inviting a scan that cannot work.
class _OrderingUnavailableCard extends StatelessWidget {
  const _OrderingUnavailableCard();

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('home-ordering-unavailable'),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surfaceContainerHigh,
      borderRadius: BorderRadius.circular(16),
    ),
    child: const Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.info_outline, color: AppColors.primary),
        SizedBox(width: 12),
        Expanded(
          child: Text(
            'Đặt món bằng QR chưa khả dụng ở bản này. Bạn vẫn xem được thực đơn và thông tin chi nhánh; '
            'khi muốn gọi món, vui lòng báo nhân viên tại quán.',
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ],
    ),
  );
}
