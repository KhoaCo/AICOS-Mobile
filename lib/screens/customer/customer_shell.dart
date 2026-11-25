import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../widgets/customer/customer_bottom_navigation.dart';
import '../../widgets/customer/customer_cart_bar.dart';
import '../../widgets/customer/customer_scope.dart';
import 'customer_home_tab.dart';
import 'customer_menu_tab.dart';
import 'customer_notifications_tab.dart';
import 'customer_orders_tab.dart';
import 'customer_profile_tab.dart';
import 'customer_scan_tab.dart';
import 'customer_unavailable_screen.dart';

/// Guest/Customer entry: six tabs, state kept per tab, no Staff login or role guard. Guests and signed-in customers
/// share this shell; only capabilities and the account tab differ.
class CustomerShell extends StatefulWidget {
  const CustomerShell({
    this.hub,
    this.initialTab = CustomerTab.home,
    super.key,
  });

  /// Tests inject their own hub; the app uses [CustomerHub.shared].
  final CustomerHub? hub;
  final CustomerTab initialTab;

  @override
  State<CustomerShell> createState() => _CustomerShellState();
}

class _CustomerShellState extends State<CustomerShell> {
  late final CustomerHub _hub = widget.hub ?? CustomerHub.shared;
  late CustomerTab _tab = widget.initialTab;

  bool get _unavailable => _hub.repository is UnavailableCustomerRepository;

  @override
  void initState() {
    super.initState();
    if (!_unavailable) _hub.start();
  }

  void _goTo(CustomerTab tab) => setState(() => _tab = tab);

  @override
  Widget build(BuildContext context) {
    if (_unavailable) return const CustomerUnavailableScreen();
    return CustomerScope(
      hub: _hub,
      goToTab: _goTo,
      child: PopScope(
        // Back from any other tab returns to Home first; from Home it leaves the guest area.
        canPop: _tab == CustomerTab.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _goTo(CustomerTab.home);
        },
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: IndexedStack(
              index: _tab.index,
              children: const [
                CustomerHomeTab(),
                CustomerMenuTab(),
                CustomerScanTab(),
                CustomerOrdersTab(),
                CustomerNotificationsTab(),
                CustomerProfileTab(),
              ],
            ),
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_tab == CustomerTab.menu || _tab == CustomerTab.orders)
                CustomerCartBar(hub: _hub),
              ListenableBuilder(
                listenable: Listenable.merge([_hub.orders, _hub.notifications]),
                builder: (context, _) => CustomerBottomNavigation(
                  selected: _tab,
                  onSelected: _goTo,
                  cartCount: _hub.orders.cartCount,
                  unreadCount: _hub.notifications.unreadCount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
