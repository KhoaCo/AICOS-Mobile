import 'dart:async';

import 'package:http/http.dart' as http;

import '../../config/main_backend_config.dart';
import '../../services/main_backend_client.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../repositories/customer/demo_customer_repository.dart';
import '../../repositories/customer/main_customer_repository.dart';
import 'customer_account_controller.dart';
import 'customer_catalog_controller.dart';
import 'customer_context_controller.dart';
import 'customer_notification_controller.dart';
import 'customer_order_controller.dart';

/// Owns the Guest/Customer controllers and routes repository events to them. It never touches Staff singletons.
class CustomerHub {
  CustomerHub({required this.repository, String Function()? newKey}) {
    context = CustomerContextController(repository);
    catalog = CustomerCatalogController(repository, context);
    orders = CustomerOrderController(repository, context, newKey: newKey);
    notifications = CustomerNotificationController(repository, context, orders);
    account = CustomerAccountController(repository, context);
    _subscription = repository.events.listen((event) {
      context.onEvent(event);
      orders.onEvent(event);
      notifications.onEvent(event);
    });
  }

  /// Demo hub for the running app in Demo Mode; Main-API mode gets the honest "unavailable" repository.
  factory CustomerHub.forApp() {
    if (!MainBackendConfig.enabled) {
      return CustomerHub(
        repository: DemoCustomerRepository(
          scenario: DemoCustomerScenario(
            latency: const Duration(milliseconds: 250),
          ),
        ),
      );
    }
    try {
      // Real Backend, R1: public browse only. Its own transport; never the Staff credentials.
      return CustomerHub(
        repository: MainCustomerRepository(
          MainBackendClient(
            baseUrl: MainBackendConfig.endpoint,
            client: http.Client(),
          ),
          tenantCode: MainBackendConfig.tenantCode,
        ),
      );
    } on FormatException {
      // A bad gateway URL must not silently fall back to Demo data.
      return CustomerHub(repository: const UnavailableCustomerRepository());
    }
  }

  static CustomerHub? _shared;

  /// One hub for the whole app session so state survives leaving and re-entering the Guest entry.
  static CustomerHub get shared => _shared ??= CustomerHub.forApp();

  final CustomerRepository repository;
  late final CustomerContextController context;
  late final CustomerCatalogController catalog;
  late final CustomerOrderController orders;
  late final CustomerNotificationController notifications;
  late final CustomerAccountController account;
  late final StreamSubscription<CustomerEvent> _subscription;
  var _started = false;

  bool get isDemo => repository.isDemo;

  /// Present only when the repository is the Demo one; Main mode has no driver and no fake confirmations.
  DemoCustomerRepository? get demo => repository is DemoCustomerRepository
      ? repository as DemoCustomerRepository
      : null;

  Future<void> start() async {
    if (_started) return;
    _started = true;
    await reload();
  }

  Future<void> reload() async {
    final caps = repository.capabilities;
    await context.load();
    await Future.wait([
      // The real menu loads itself once the first branch is known (context listener); Demo loads directly.
      if (caps.browse) catalog.load(),
      if (caps.notifications) notifications.load(),
    ]);
  }

  void dispose() {
    _subscription.cancel();
    orders.dispose();
    notifications.dispose();
    account.dispose();
    context.dispose();
    catalog.dispose();
  }
}
