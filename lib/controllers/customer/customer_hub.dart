import 'dart:async';

import 'package:flutter/foundation.dart' show Listenable, ValueListenable;
import 'package:flutter/widgets.dart' show BuildContext;
import 'package:http/http.dart' as http;

import '../../config/main_backend_config.dart';
import '../../models/customer/ai_models.dart' show AiChatMessage;
import '../../models/customer/customer_models.dart' show LiveStatus;
import '../../services/main_backend_client.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../repositories/customer/demo_customer_repository.dart';
import '../../repositories/customer/demo_pickup_repository.dart';
import '../../repositories/customer/main_customer_repository.dart';
import '../../repositories/customer/main_pickup_repository.dart';
import '../../repositories/customer/main_engage_repository.dart';
import '../../repositories/customer/main_table_bill_repository.dart';
import '../../repositories/customer/main_voucher_repository.dart';
import '../../repositories/customer/pickup_repository.dart';
import 'customer_account_controller.dart';
import 'customer_catalog_controller.dart';
import 'customer_context_controller.dart';
import 'customer_live_orders_controller.dart';
import 'customer_notification_controller.dart';
import 'customer_order_controller.dart';
import 'pickup_controller.dart';

/// Owns the Guest/Customer controllers and routes repository events to them. It never touches Staff singletons.
class CustomerHub {
  CustomerHub({
    required this.repository,
    String Function()? newKey,
    PickupRepository? pickupRepository,
    DateTime Function()? clock,
    Duration? liveOrdersPollInterval,
  }) {
    context = CustomerContextController(repository);
    context.onCapabilitiesLearned = _onCapabilitiesLearned;
    catalog = CustomerCatalogController(repository, context);
    orders = CustomerOrderController(
      repository,
      context,
      newKey: newKey,
      productResolver: catalog.productById,
    );
    notifications = CustomerNotificationController(repository, context, orders);
    account = CustomerAccountController(repository, context);
    liveOrders = CustomerLiveOrdersController(
      repository,
      context,
      pollInterval: liveOrdersPollInterval,
    );
    vouchers = repository is MainCustomerRepository
        ? MainVoucherRepository(repository as MainCustomerRepository)
        : null;
    engage = repository is MainCustomerRepository
        ? MainEngageRepository(repository as MainCustomerRepository)
        : null;
    tableBill = repository is MainCustomerRepository
        ? MainTableBillRepository(repository as MainCustomerRepository)
        : null;
    orders.onOrderPlaced = () {
      if (context.identity != null) unawaited(account.load(silent: true));
    };
    notifications.onNewServerItems = () =>
        unawaited(context.refreshIdentity(force: true));
    final pickupRepo =
        pickupRepository ?? _pickupFor(repository, context, clock);
    _pickupRepository = pickupRepo;
    if (pickupRepo != null) {
      pickup = PickupController(
        pickupRepo,
        repository,
        context,
        newKey: newKey,
        clock: clock,
      );
      if (pickupRepo is Listenable) {
        _pickupListenable = pickupRepo as Listenable;
        _pickupListenable!.addListener(_onPickupRepositoryChanged);
      }
    }
    // Signing in loads the customer's pickup orders; signing out drops them (the draft cart stays on the phone, unsent).
    // Either way the AI chat of the previous person is dropped.
    _lastIdentity = context.identity?.id;
    if (_lastIdentity != null) liveOrders.onSignedIn();
    context.addListener(_onIdentityChanged);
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
        liveOrdersPollInterval: const Duration(seconds: 30),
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

  /// Opens the camera and returns the text of a table QR code (null = the guest backed out). The app sets it to the real scanner page;
  /// widget tests set a fake, because a test has no camera.
  Future<String?> Function(BuildContext context)? scanLauncher;
  late final CustomerContextController context;
  late final CustomerCatalogController catalog;
  late final CustomerOrderController orders;
  late final CustomerNotificationController notifications;
  late final CustomerAccountController account;

  /// The member's open orders placed at the counter, to take away or ahead of time (read from the account, not from the table).
  late final CustomerLiveOrdersController liveOrders;

  /// The Smart Barista chat of whoever uses the app now (guest or member), kept while the app runs so closing the chat loses nothing.
  /// It is dropped when the person changes (sign-in or sign-out): a member never sees the guest's chat, nor the next person theirs.
  final List<AiChatMessage> aiChat = [];

  /// How many chat messages are kept; older ones fall off the top.
  static const aiChatLimit = 30;

  /// Where the person left the round «Hỏi AI» button, as a share (0 to 1) of the free width and height: (1, 1) is the bottom right
  /// corner it starts in. Kept here so it stays put when the screen is left and opened again.
  double aiFabX = 1, aiFabY = 1;

  /// Whether the short «Hỏi AI» label next to the round button has been shown (once per app run, so it explains the icon
  /// to a new person without nagging).
  bool aiFabHintShown = false;

  void keepAiChat(AiChatMessage message) {
    aiChat.add(message);
    if (aiChat.length > aiChatLimit) {
      aiChat.removeRange(0, aiChat.length - aiChatLimit);
    }
  }

  /// The member's vouchers and the voucher hunt (Main API only; Demo keeps its fixture vouchers on the account controller).
  late final MainVoucherRepository? vouchers;

  /// Order feedback and taste preferences (Main API only).
  late final MainEngageRepository? engage;

  /// Calling staff to pay and paying the whole table bill online (Main API only).
  late final MainTableBillRepository? tableBill;

  /// The pre-order (pickup) flow; null when the repository cannot offer it. It never shares state with the table order controller.
  PickupController? pickup;
  PickupRepository? _pickupRepository;
  Listenable? _pickupListenable;

  /// The Demo pre-order driver (plays the bank and the shop); null in Main-API mode, which has no driver and no fake confirmations.
  DemoPickupRepository? get demoPickup =>
      _pickupRepository is DemoPickupRepository
      ? _pickupRepository as DemoPickupRepository
      : null;
  String? _lastIdentity;
  late final StreamSubscription<CustomerEvent> _subscription;

  static PickupRepository? _pickupFor(
    CustomerRepository repository,
    CustomerContextController context,
    DateTime Function()? clock,
  ) {
    if (repository is DemoCustomerRepository) {
      return DemoPickupRepository(
        clock: clock,
        scenario: repository.scenario,
        signedIn: () => context.identity != null,
      );
    }
    if (repository is MainCustomerRepository) {
      return MainPickupRepository(repository);
    }
    return null;
  }

  void _onIdentityChanged() {
    final id = context.identity?.id;
    if (id == _lastIdentity) return;
    _lastIdentity = id;
    aiChat.clear();
    if (id == null) {
      pickup?.onSignedOut();
      liveOrders.onSignedOut();
    } else {
      unawaited(pickup?.refreshOrders());
      liveOrders.onSignedIn();
    }
  }

  void _onPickupRepositoryChanged() =>
      unawaited(pickup?.refreshOrders(silent: true));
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

  /// The server answered late (the first ask failed): what only an answer can switch on loads now. The menu loads itself.
  void _onCapabilitiesLearned() {
    if (repository.capabilities.notifications) unawaited(notifications.load());
  }

  Future<void> reload() async {
    // The context asks the server what it can do first, so the capabilities read below are the fresh ones.
    await context.load();
    final caps = repository.capabilities;
    await Future.wait([
      // The real menu loads itself once the first branch is known (context listener); Demo loads directly.
      if (caps.browse) catalog.load(),
      if (caps.notifications) notifications.load(),
    ]);
  }

  /// How the orders of the table are followed (see [LiveStatus]); the orders tab shows it.
  ValueListenable<LiveStatus> get live => repository.liveStatus;

  /// The app came back to the foreground: the channel may have been cut while it was away, so the table is read again right away.
  Future<void> onResumed() async {
    if (repository.isDemo) return;
    unawaited(notifications.refresh());
    unawaited(liveOrders.refresh());
    unawaited(context.refreshIdentity(force: true));
    unawaited(context.recheckCapabilities());
    if (context.session == null) return;
    await orders.refresh();
  }

  void dispose() {
    repository.watchSession(null);
    _subscription.cancel();
    context.removeListener(_onIdentityChanged);
    _pickupListenable?.removeListener(_onPickupRepositoryChanged);
    pickup?.dispose();
    liveOrders.dispose();
    orders.dispose();
    notifications.dispose();
    account.dispose();
    context.dispose();
    catalog.dispose();
  }
}
