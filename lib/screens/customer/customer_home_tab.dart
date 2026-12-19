import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../controllers/customer/customer_context_controller.dart';
import '../../controllers/customer/customer_hub.dart';
import '../../controllers/customer/customer_notification_controller.dart';
import '../../theme/app_theme.dart';
import '../../widgets/customer/branch_picker_sheet.dart';
import '../../widgets/customer/customer_cart_bar.dart';
import '../../widgets/customer/customer_info_sheets.dart';
import '../../widgets/customer/customer_product_card.dart';
import '../../widgets/customer/customer_product_flow.dart';
import '../../widgets/customer/customer_scope.dart';
import '../../widgets/customer/customer_state_views.dart';
import '../../widgets/customer/customer_table_banner.dart';
import '../../widgets/desktop/aicos_logo_on_dark.dart';
import 'customer_vouchers_screen.dart';
import 'indoor_map_screen.dart';
import 'pickup/pickup_screens.dart';

/// How far the first card rides up over the dark header.
const _overlap = 40.0;

/// Home: a dark header (greeting, branch, bell and cart), a banner that rides over it, the current table, four quick actions and the
/// featured drinks. Public — no QR or login needed.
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
        hub.account,
      ]),
      builder: (context, _) {
        final ctx = hub.context;
        final caps = hub.repository.capabilities;
        // The header reaches the top of the screen by itself; the states without it keep clear of the status bar.
        if (ctx.status == LoadStatus.error && ctx.branch == null) {
          return SafeArea(
            child: CustomerErrorView(
              message: ctx.error ?? 'Không tải được dữ liệu.',
              onRetry: hub.reload,
            ),
          );
        }
        if (ctx.branch == null) {
          return const SafeArea(child: CustomerLoadingView());
        }
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle.light,
          child: CustomerContentBox(
            maxWidth: 760,
            child: ListView(
              key: const PageStorageKey('customer-home'),
              padding: EdgeInsets.zero,
              children: [
                _Header(hub: hub, scope: scope),
                // The banner and everything after it ride up over the header; the strip this leaves at the end is the page's bottom space.
                Transform.translate(
                  offset: const Offset(0, -_overlap),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _banner(context, hub, scope),
                        const SizedBox(height: 14),
                        if (!caps.scan) ...[
                          const _OrderingUnavailableCard(),
                          const SizedBox(height: 14),
                        ] else if (ctx.session != null) ...[
                          CustomerTableBanner(
                            controller: ctx,
                            onMap: () => openIndoorMap(context, hub),
                          ),
                          const SizedBox(height: 14),
                        ],
                        _QuickActions(hub: hub, scope: scope),
                        if (caps.browse && hub.catalog.featured.isNotEmpty) ...[
                          const SizedBox(height: 20),
                          _Title(
                            'Món bán chạy',
                            action: 'Xem tất cả',
                            onAction: () => scope.goToTab(CustomerTab.menu),
                          ),
                          const SizedBox(height: 10),
                          _Featured(hub: hub),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// The card over the header: the member's own voucher when there is one, else the shop's banner (Demo), else the slogan.
  Widget _banner(BuildContext context, CustomerHub hub, CustomerScope scope) {
    final now = DateTime.now();
    final vouchers = [
      for (final v in hub.account.vouchers)
        if (v.expiresAt.isAfter(now) && !v.birthday) v,
    ];
    if (hub.context.identity != null && vouchers.isNotEmpty) {
      final v = vouchers.first;
      return _PromoHero(
        label: 'ƯU ĐÃI CỦA BẠN',
        title: v.title,
        subtitle: v.description,
        icon: '🎟️',
        action: 'Xem ví ưu đãi',
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CustomerVouchersScreen(hub: hub),
          ),
        ),
      );
    }
    final banners = hub.catalog.banners;
    if (banners.isNotEmpty) {
      final b = banners.first;
      final product = b.productId == null
          ? null
          : hub.catalog.productById(b.productId!);
      return _PromoHero(
        label: 'NỔI BẬT HÔM NAY',
        title: b.title,
        subtitle: b.subtitle,
        icon: b.icon,
        action: 'Đặt ngay',
        onTap: () => product == null
            ? scope.goToTab(CustomerTab.menu)
            : openProductSheet(context, hub, product),
      );
    }
    return _Hero(onExplore: () => scope.goToTab(CustomerTab.menu));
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
    final top = MediaQuery.paddingOf(context).top;
    return Container(
      padding: EdgeInsets.fromLTRB(16, top + 10, 8, _overlap + 16),
      decoration: const BoxDecoration(
        // The same brown gradient as the account header and the chat.
        gradient: LinearGradient(
          colors: [AppColors.primary, AppColors.primaryContainer],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      child: Row(
        children: [
          const AicosLogoOnDark(width: 52),
          const SizedBox(width: 12),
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
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (hub.isDemo) const DemoBadge(),
                  ],
                ),
                InkWell(
                  key: const ValueKey('branch-chip'),
                  borderRadius: BorderRadius.circular(999),
                  onTap: () => showBranchPicker(context, ctx),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: .16),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.place_outlined,
                                size: 16,
                                color: AppColors.primaryFixed,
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
                                    color: Colors.white,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const Icon(
                                Icons.arrow_drop_down,
                                size: 22,
                                color: Colors.white,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (hub.repository.capabilities.notifications)
            IconButton(
              key: const ValueKey('home-bell'),
              tooltip: unread == 0
                  ? 'Thông báo'
                  : 'Thông báo, $unread chưa đọc',
              color: Colors.white,
              onPressed: () => scope.goToTab(CustomerTab.notifications),
              // The bell is the only way into the notifications, so it carries the number of unread ones.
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
              color: Colors.white,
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
      ),
    );
  }
}

/// The slogan card, for when there is no voucher and no banner to show.
class _Hero extends StatelessWidget {
  const _Hero({required this.onExplore});
  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) => _PromoHero(
    label: '',
    title: 'Một chút cà phê,\nmột chút bình yên.',
    subtitle: '',
    icon: '☕',
    action: 'Khám phá menu',
    onTap: onExplore,
  );
}

/// The card that rides over the header: a small label, a big title, one line under it and a button.
class _PromoHero extends StatelessWidget {
  const _PromoHero({
    required this.label,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.action,
    required this.onTap,
  });
  final String label, title, subtitle, icon, action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 14, 12, 14),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(20),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.primaryContainer, AppColors.primary],
      ),
      border: Border.all(color: AppColors.secondaryContainer, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 14,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (label.isNotEmpty) ...[
                Text(
                  label,
                  style: const TextStyle(
                    color: AppColors.secondaryContainer,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 4),
              ],
              Text(
                title,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.onPrimary,
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  height: 1.25,
                ),
              ),
              if (subtitle.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppColors.primaryFixed,
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              FilledButton(
                key: const ValueKey('hero-menu'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.secondaryContainer,
                  foregroundColor: AppColors.onSecondaryContainer,
                  minimumSize: const Size(48, 48),
                ),
                onPressed: onTap,
                child: Text('$action →'),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(icon, style: const TextStyle(fontSize: 52)),
      ],
    ),
  );
}

/// One row of up to four quick actions: scan the table QR, pre-order, offers and the map.
class _QuickActions extends StatelessWidget {
  const _QuickActions({required this.hub, required this.scope});
  final CustomerHub hub;
  final CustomerScope scope;

  @override
  Widget build(BuildContext context) {
    final caps = hub.repository.capabilities;
    final items = <(String, String, IconData, VoidCallback)>[
      if (caps.scan)
        (
          'home-scan-card',
          'Quét QR bàn',
          Icons.qr_code_scanner,
          () => scope.goToTab(CustomerTab.scan),
        ),
      if (hub.pickup != null)
        (
          'home-pickup',
          'Đặt hẹn lấy',
          Icons.shopping_bag_outlined,
          () => openPickupFlow(context, hub),
        ),
      (
        'util-promo',
        'Ưu đãi',
        Icons.local_offer_outlined,
        () {
          if (!caps.notifications) {
            showFeatureUnavailable(context, 'Ưu đãi');
            return;
          }
          hub.notifications.setFilter(NotificationFilter.promo);
          scope.goToTab(CustomerTab.notifications);
        },
      ),
      (
        'util-map',
        'Bản đồ quán',
        Icons.map_outlined,
        () => caps.map
            ? openIndoorMap(context, hub)
            : showFeatureUnavailable(context, 'Bản đồ quán'),
      ),
    ];
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: _QuickTile(
                key: ValueKey(items[i].$1),
                label: items[i].$2,
                icon: items[i].$3,
                onTap: items[i].$4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.label,
    required this.icon,
    required this.onTap,
    super.key,
  });
  final String label;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.white,
    borderRadius: BorderRadius.circular(16),
    child: InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 88),
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
        decoration: BoxDecoration(
          // A filled box: without a colour its shadow would be drawn across the inside of the tile.
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.outlineVariant),
          boxShadow: const [
            BoxShadow(
              color: Color(0x12000000),
              blurRadius: 8,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: AppColors.secondary),
            const SizedBox(height: 8),
            Text(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.onSurface,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.2,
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
        // Shares the row with the title, so at a big text size both wrap instead of running off the screen.
        Flexible(
          child: TextButton(
            key: const ValueKey('home-see-all'),
            onPressed: onAction,
            child: Text('$action ›', textAlign: TextAlign.end),
          ),
        ),
    ],
  );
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
