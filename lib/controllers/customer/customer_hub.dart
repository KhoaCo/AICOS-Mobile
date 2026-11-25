import 'dart:async';

import '../../config/main_backend_config.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../repositories/customer/demo_customer_repository.dart';
import 'customer_account_controller.dart';
import 'customer_catalog_controller.dart';
import 'customer_context_controller.dart';
import 'customer_notification_controller.dart';
import 'customer_order_controller.dart';

/// Owns the Guest/Customer controllers and routes repository events to them. It never touches Staff singletons.
class CustomerHub {
  CustomerHub({required this.repository, String Function()? newKey}) {
    context = CustomerContextController(repository);
    catalog = CustomerCatalogController(repository);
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
  factory CustomerHub.forApp() => CustomerHub(
    repository: MainBackendConfig.enabled
        ? const UnavailableCustomerRepository()
        : DemoCustomerRepository(
            scenario: DemoCustomerScenario(
              latency: const Duration(milliseconds: 250),
            ),
          ),
  );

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
    await Future.wait([context.load(), catalog.load(), notifications.load()]);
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
