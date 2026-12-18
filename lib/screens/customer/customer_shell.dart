import 'dart:async';

import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../widgets/customer/ai_chat_fab.dart';
import '../../widgets/customer/customer_bottom_navigation.dart';
import '../../widgets/customer/customer_cart_bar.dart';
import '../../widgets/customer/customer_order_status_bar.dart';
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

class _CustomerShellState extends State<CustomerShell>
    with WidgetsBindingObserver {
  late final CustomerHub _hub = widget.hub ?? CustomerHub.shared;
  late CustomerTab _tab = widget.initialTab;

  bool get _unavailable => _hub.repository is UnavailableCustomerRepository;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!_unavailable) {
      _hub.start();
      // Coming back to the guest area while seated at a table: follow its orders again.
      _hub.repository.watchSession(_hub.context.session?.id);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // Nobody is looking at the orders any more: stop the live channel and its timers (the table stays remembered and is followed again on return).
    _hub.repository.watchSession(null);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // The phone may have cut the live channel while the app was away: read the table again as soon as it is back.
    if (state == AppLifecycleState.resumed && !_unavailable) {
      _hub.onResumed();
    }
  }

  void _goTo(CustomerTab tab) {
    setState(() => _tab = tab);
    // Opening the notifications reads the member's inbox again (the server writes a notification a moment after an order changes).
    if (tab == CustomerTab.notifications) {
      unawaited(_hub.notifications.refresh());
    }
    // Opening the account reads the tier and points again: a payment earns them after the sign-in.
    if (tab == CustomerTab.profile) {
      unawaited(_hub.context.refreshIdentity(force: true));
    }
  }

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
            // The account page has a dark header that reaches the top of the screen and pads itself below the status bar.
            top: _tab != CustomerTab.profile && _tab != CustomerTab.home,
            bottom: false,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IndexedStack(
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
                // The «Hỏi AI» button floats over the page and can be dragged; the scan tab is left clear.
                if (_tab != CustomerTab.scan) const AiChatFab(),
              ],
            ),
          ),
          bottomNavigationBar: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The drinks being made follow the person across the tabs; the scan tab stays clear and the orders tab shows them already.
              if (_tab != CustomerTab.scan && _tab != CustomerTab.orders)
                CustomerOrderStatusBar(
                  hub: _hub,
                  onOpen: () => _goTo(CustomerTab.orders),
                ),
              if (_tab == CustomerTab.menu || _tab == CustomerTab.orders)
                CustomerCartBar(hub: _hub),
              ListenableBuilder(
                listenable: _hub.orders,
                builder: (context, _) => CustomerBottomNavigation(
                  selected: _tab,
                  onSelected: _goTo,
                  cartCount: _hub.orders.cartCount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
