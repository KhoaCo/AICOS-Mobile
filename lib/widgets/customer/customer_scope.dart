import 'package:flutter/material.dart';

import '../../controllers/customer/customer_hub.dart';

enum CustomerTab { home, menu, scan, orders, notifications, profile }

/// Gives every Guest/Customer widget the hub and a way to switch tabs without Staff routes or singletons.
class CustomerScope extends InheritedWidget {
  const CustomerScope({
    required this.hub,
    required this.goToTab,
    required super.child,
    super.key,
  });

  final CustomerHub hub;
  final void Function(CustomerTab tab) goToTab;

  static CustomerScope of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<CustomerScope>();
    assert(scope != null, 'CustomerScope missing above this widget');
    return scope!;
  }

  @override
  bool updateShouldNotify(CustomerScope oldWidget) =>
      hub != oldWidget.hub || goToTab != oldWidget.goToTab;
}
