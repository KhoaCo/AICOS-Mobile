import 'dart:math';

import '../models/customer_loyalty.dart';
import '../models/customer_models.dart';
import '../models/customer_order.dart';
import '../models/order_creation_models.dart';
import 'customer_repository.dart';
import 'mock_product_repository.dart';
import 'product_catalog_repository.dart';

/// In-memory guest and member data for building the screens without the Backend. Rules mirror the Backend:
/// 1 point per 10.000đ once paid, a voucher is used once, a member cancels before the bar starts, paid cancels need a bank account.
class DemoCustomerRepository implements CustomerRepository {
  DemoCustomerRepository({
    Duration latency = const Duration(milliseconds: 350),
    DateTime Function()? clock,
  }) : _latency = latency,
       _clock = clock ?? DateTime.now {
    final now = _clock();
    _orders.addAll([
      CustomerOrder(
        id: 'ord-seed-1',
        orderCode: 'ORD-20261117-A1B2C3',
        type: CustomerOrderType.takeaway,
        status: CustomerOrderStatus.completed,
        paymentStatus: CustomerPaymentStatus.paid,
        lines: const [
          CustomerOrderLine(
            name: 'Phin Sữa Đá Đậm Vị',
            quantity: 1,
            unitPrice: 45000,
            options: ['Size M', '50% đường'],
          ),
        ],
        subtotal: 45000,
        discount: 0,
        createdAt: now.subtract(const Duration(days: 2)),
        pickupAt: now.subtract(const Duration(days: 2, hours: -1)),
        branchName: 'Demo Quận 1',
      ),
      CustomerOrder(
        id: 'ord-seed-2',
        orderCode: 'ORD-20261115-9F8E7D',
        type: CustomerOrderType.dineIn,
        status: CustomerOrderStatus.cancelled,
        paymentStatus: CustomerPaymentStatus.unpaid,
        lines: const [
          CustomerOrderLine(
            name: 'Bạc Xỉu Hạnh Nhân',
            quantity: 2,
            unitPrice: 45000,
          ),
        ],
        subtotal: 90000,
        discount: 0,
        createdAt: now.subtract(const Duration(days: 4)),
        branchName: 'Demo Quận 3',
        tableCode: 'B05',
        cancelReason: 'Đặt nhầm món',
      ),
    ]);
  }

  static const demoEmail = 'khach@aicos.vn';
  static const demoPassword = '123456';

  final Duration _latency;
  final DateTime Function() _clock;
  final _random = Random();
  final _catalog = const MockProductRepository();

  CustomerAccount _account = const CustomerAccount(
    id: 'cus-demo-1',
    fullName: 'Nguyễn Minh Khách',
    email: demoEmail,
    phone: '0901234567',
    taste: 'Ít ngọt, thích cà phê sữa',
  );
  final List<CustomerOrder> _orders = [];
  final Set<String> _usedVoucherCodes = {};
  final List<CustomerVoucher> _vouchers = [
    CustomerVoucher(
      id: 'v1',
      code: 'CHAOBAN20',
      percent: false,
      value: 20000,
      minOrder: 50000,
      expiresAt: DateTime(2026, 12, 31),
    ),
    CustomerVoucher(
      id: 'v2',
      code: 'GIAM10',
      percent: true,
      value: 10,
      minOrder: 0,
      expiresAt: DateTime(2026, 12, 15),
    ),
  ];
  final List<HuntVoucher> _hunts = const [
    HuntVoucher(
      id: 'h1',
      title: 'Giảm 30.000đ cho đơn kế tiếp',
      requiredOrders: 3,
      minPerOrder: 40000,
      ordersDone: 3,
      claimed: false,
    ),
    HuntVoucher(
      id: 'h2',
      title: 'Tặng 1 ly size M',
      requiredOrders: 5,
      minPerOrder: 50000,
      ordersDone: 2,
      claimed: false,
    ),
  ].toList();
  int _points = 120;
  int _lifetimePoints = 860;
  final List<LoyaltyEntry> _history = [
    LoyaltyEntry(
      points: 4,
      note: 'Đơn #A1B2C3 · 45.000đ',
      at: DateTime(2026, 11, 17, 9, 12),
    ),
    LoyaltyEntry(
      points: -50,
      note: 'Đổi voucher giảm 5.000đ',
      at: DateTime(2026, 11, 12, 15, 40),
    ),
    LoyaltyEntry(
      points: 7,
      note: 'Đơn #9F8E7D · 72.000đ',
      at: DateTime(2026, 11, 10, 18, 5),
    ),
  ];
  final List<CustomerNotification> _notifications = [
    CustomerNotification(
      id: 'n1',
      title: 'Chào mừng bạn đến Demo Coffee',
      body: 'Bạn có voucher CHAOBAN20 giảm 20.000đ cho đơn từ 50.000đ.',
      at: DateTime(2026, 11, 18, 8),
    ),
    CustomerNotification(
      id: 'n2',
      title: 'Săn voucher',
      body: 'Bạn đã đủ 3 đơn, nhận voucher giảm 30.000đ ở mục Tích điểm.',
      at: DateTime(2026, 11, 17, 20, 30),
    ),
  ];

  static const _brands = [
    CustomerBrand(
      id: 'b-demo',
      code: 'demo',
      name: 'Demo Coffee',
      description: 'Cà phê rang xay và trà trái cây',
      branchCount: 3,
    ),
    CustomerBrand(
      id: 'b-caphenha',
      code: 'caphenha',
      name: 'Cà Phê Nhà',
      description: 'Cà phê phin, bánh ngọt mỗi ngày',
      branchCount: 2,
    ),
  ];
  static const _branches = {
    'demo': [
      CustomerBranch(
        id: 'br-q1',
        name: 'Demo Quận 1',
        address: '12 Lê Lợi, Q.1, TP.HCM',
        openingTime: '07:00',
        closingTime: '22:00',
      ),
      CustomerBranch(
        id: 'br-q3',
        name: 'Demo Quận 3',
        address: '88 Võ Văn Tần, Q.3, TP.HCM',
        openingTime: '07:00',
        closingTime: '22:00',
      ),
      CustomerBranch(
        id: 'br-q7',
        name: 'Demo Quận 7',
        address: '5 Nguyễn Thị Thập, Q.7',
        openingTime: '07:00',
        closingTime: '22:00',
        isOpen: false,
      ),
    ],
    'caphenha': [
      CustomerBranch(
        id: 'br-pn',
        name: 'Cà Phê Nhà Phú Nhuận',
        address: '30 Phan Xích Long, Phú Nhuận',
        openingTime: '06:30',
        closingTime: '21:30',
      ),
      CustomerBranch(
        id: 'br-td',
        name: 'Cà Phê Nhà Thủ Đức',
        address: '1 Võ Văn Ngân, Thủ Đức',
        openingTime: '06:30',
        closingTime: '21:30',
      ),
    ],
  };

  Future<T> _later<T>(T Function() answer) async {
    if (_latency > Duration.zero) await Future<void>.delayed(_latency);
    return answer();
  }

  String _code() =>
      List.generate(6, (_) => '0123456789ABCDEF'[_random.nextInt(16)]).join();

  // ---------------------------------------------------------------- account
  @override
  Future<CustomerAccount> signIn(String login, String password) => _later(() {
    if (login.trim().toLowerCase() != demoEmail || password != demoPassword) {
      throw const CustomerException('Email hoặc mật khẩu chưa đúng.');
    }
    return _account;
  });

  @override
  Future<CustomerAccount> register({
    required String fullName,
    required String email,
    required String password,
  }) => _later(() {
    if (email.trim().toLowerCase() == demoEmail) {
      throw const CustomerException(
        'Email này đã có tài khoản. Hãy đăng nhập.',
      );
    }
    _account = CustomerAccount(
      id: 'cus-${_code()}',
      fullName: fullName.trim(),
      email: email.trim().toLowerCase(),
    );
    _points = 0;
    _lifetimePoints = 0;
    _history.clear();
    return _account;
  });

  @override
  Future<void> requestPasswordReset(String email) => _later(() {});

  @override
  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) => _later(() {
    if (code != '123456') {
      throw const CustomerException(
        'Mã xác nhận chưa đúng. Bản demo dùng mã 123456.',
      );
    }
  });

  @override
  Future<CustomerAccount> updateProfile(CustomerAccount account) =>
      _later(() => _account = account);

  @override
  Future<void> eraseMyData(String password) => _later(() {
    if (password != demoPassword) {
      throw const CustomerException('Mật khẩu chưa đúng.');
    }
  });

  // ---------------------------------------------------------------- brands and branches
  @override
  Future<List<CustomerBrand>> brands() => _later(() => _brands);

  @override
  Future<void> selectBrand(CustomerBrand brand) => _later(() {});

  @override
  Future<List<CustomerBranch>> branches(String brandCode) =>
      _later(() => _branches[brandCode] ?? const []);

  // ---------------------------------------------------------------- menu
  @override
  Future<ProductCatalogData> menu(String branchId) => _later(
    () => ProductCatalogData(
      products: _catalog.products,
      toppings: _catalog.toppings,
    ),
  );

  @override
  Future<List<BestSeller>> bestSellers(String branchId) => _later(() {
    final products = _catalog.products.where((p) => p.available).toList();
    return [
      for (var i = 0; i < min(6, products.length); i++)
        BestSeller(
          productId: products[i].id,
          soldLast30Days: 120 - i * 14,
          orderedByMe: i < 2 ? 5 - i * 2 : 0,
        ),
    ];
  });

  // ---------------------------------------------------------------- table QR
  @override
  List<String> get demoTableCodes => const ['A01', 'A02', 'B05', 'VIP1'];

  @override
  Future<TableSession> scanTable(String qrToken) => _later(() {
    final code = qrToken.trim().toUpperCase();
    if (code.isEmpty) throw const CustomerException('Mã QR không hợp lệ.');
    return TableSession(
      sessionId: 'ses-$code',
      sessionToken: 'demo-session-$code',
      tableCode: code,
      branch: _branches['demo']!.first,
      brandName: _brands.first.name,
    );
  });

  @override
  Future<CustomerOrder> placeTableOrder(
    TableSession table,
    List<CartItem> cart, {
    String? voucherCode,
  }) => _later(() {
    final order = _newOrder(
      cart,
      CustomerOrderType.dineIn,
      table.branch.name,
      table: table.tableCode,
      voucherCode: voucherCode,
    );
    _orders.insert(0, order);
    return order;
  });

  @override
  Future<List<CustomerOrder>> tableOrders(TableSession table) => _later(
    () => _orders
        .where((o) => o.tableCode == table.tableCode)
        .map(_advance)
        .toList(),
  );

  @override
  Future<void> callStaff(TableSession table, {required bool cash}) =>
      _later(() {});

  // ---------------------------------------------------------------- takeaway
  @override
  Future<List<PickupSlot>> pickupSlots(String branchId, DateTime day) => _later(
    () {
      final now = _clock();
      final slots = <PickupSlot>[];
      for (var minutes = 7 * 60; minutes <= 21 * 60 + 45; minutes += 15) {
        final start = DateTime(
          day.year,
          day.month,
          day.day,
          minutes ~/ 60,
          minutes % 60,
        );
        if (start.isBefore(now.add(const Duration(minutes: 15)))) continue;
        slots.add(
          PickupSlot(
            start: start,
            remaining: (minutes ~/ 15) % 5 == 0 ? 0 : 10 - (minutes ~/ 15) % 10,
          ),
        );
      }
      return slots;
    },
  );

  @override
  Future<CustomerOrder> placeTakeaway(
    CustomerBranch branch,
    PickupSlot slot,
    List<CartItem> cart, {
    String? voucherCode,
  }) => _later(() {
    if (slot.remaining <= 0) {
      throw const CustomerException('Khung giờ này đã đầy, chọn giờ khác nhé.');
    }
    final order = _newOrder(
      cart,
      CustomerOrderType.takeaway,
      branch.name,
      pickupAt: slot.start,
      voucherCode: voucherCode,
    );
    _orders.insert(0, order);
    return order;
  });

  CustomerOrder _newOrder(
    List<CartItem> cart,
    CustomerOrderType type,
    String branchName, {
    String? table,
    DateTime? pickupAt,
    String? voucherCode,
  }) {
    if (cart.isEmpty) throw const CustomerException('Giỏ hàng đang trống.');
    final subtotal = cart.fold<int>(0, (sum, item) => sum + item.totalPrice);
    final discount = voucherCode == null
        ? 0
        : _voucherDiscount(voucherCode, subtotal);
    if (voucherCode != null) _usedVoucherCodes.add(voucherCode.toUpperCase());
    final now = _clock();
    final day =
        '${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}';
    return CustomerOrder(
      id: 'ord-${_code()}',
      orderCode: 'ORD-$day-${_code()}',
      type: type,
      status: CustomerOrderStatus.pendingPayment,
      paymentStatus: CustomerPaymentStatus.unpaid,
      lines: [
        for (final item in cart)
          CustomerOrderLine(
            name: item.product.name,
            quantity: item.quantity,
            unitPrice: item.unitPrice,
            options: [
              ...item.optionLabels,
              for (final t in item.toppings)
                t.quantity > 1
                    ? '${t.topping.name} x${t.quantity}'
                    : t.topping.name,
            ],
          ),
      ],
      subtotal: subtotal,
      discount: discount,
      createdAt: now,
      branchName: branchName,
      tableCode: table,
      pickupAt: pickupAt,
      voucherCode: voucherCode,
    );
  }

  /// Paid orders move along by themselves in the demo so the tracking screens have something to show.
  CustomerOrder _advance(CustomerOrder order) {
    if (order.paymentStatus != CustomerPaymentStatus.paid ||
        !order.status.isOpen) {
      return order;
    }
    final age = _clock().difference(order.createdAt).inSeconds;
    final next = age > 90
        ? CustomerOrderStatus.ready
        : age > 40
        ? CustomerOrderStatus.preparing
        : CustomerOrderStatus.waiting;
    if (next == order.status) return order;
    final updated = order.copyWith(status: next);
    _replace(updated);
    return updated;
  }

  void _replace(CustomerOrder order) {
    final i = _orders.indexWhere((o) => o.id == order.id);
    if (i >= 0) _orders[i] = order;
  }

  // ---------------------------------------------------------------- payment
  @override
  Future<List<CustomerPayMethod>> payMethods(String branchId) => _later(
    () => const [
      CustomerPayMethod.payOs,
      CustomerPayMethod.momo,
      CustomerPayMethod.zaloPay,
      CustomerPayMethod.mock,
    ],
  );

  @override
  Future<PaymentReceipt> pay(
    CustomerOrder order,
    CustomerPayMethod method, {
    required bool succeed,
  }) => _later(() {
    if (!succeed) {
      throw const CustomerException(
        'Giao dịch không thành công, bạn chưa bị trừ tiền. Thử lại hoặc chọn cách khác.',
      );
    }
    final paid = order.copyWith(
      status: CustomerOrderStatus.waiting,
      paymentStatus: CustomerPaymentStatus.paid,
    );
    _replace(paid);
    final earned = paid.total ~/ 10000;
    if (earned > 0) {
      _points += earned;
      _lifetimePoints += earned;
      _history.insert(
        0,
        LoyaltyEntry(
          points: earned,
          note: 'Đơn ${paid.shortCode} · ${paid.total}đ',
          at: _clock(),
        ),
      );
    }
    _notifications.insert(
      0,
      CustomerNotification(
        id: 'n-${_code()}',
        title: 'Đã thanh toán ${paid.shortCode}',
        body: 'Quán đã nhận đơn của bạn. Bạn được cộng $earned điểm.',
        at: _clock(),
      ),
    );
    return PaymentReceipt(
      paymentId: 'pay-${_code()}',
      transactionRef: 'SIM-${_code()}',
      order: paid,
      method: method,
      amount: paid.total,
      paidAt: _clock(),
    );
  });

  // ---------------------------------------------------------------- my orders
  @override
  Future<List<CustomerOrder>> myOrders() =>
      _later(() => _orders.map(_advance).toList());

  @override
  Future<CustomerOrder> cancel(
    CustomerOrder order,
    CancelRequest request,
  ) => _later(() {
    final current = _orders.firstWhere(
      (o) => o.id == order.id,
      orElse: () => order,
    );
    if (!current.status.cancellable) {
      throw const CustomerException(
        'Quán đã bắt đầu pha đơn này nên không hủy được. Bạn nhờ nhân viên giúp nhé.',
      );
    }
    final paid = current.paymentStatus == CustomerPaymentStatus.paid;
    if (paid && (request.bankAccountNumber ?? '').trim().isEmpty) {
      throw const CustomerException(
        'Đơn đã thanh toán: nhập tài khoản ngân hàng để nhận tiền hoàn.',
      );
    }
    final cancelled = current.copyWith(
      status: CustomerOrderStatus.cancelled,
      cancelReason: request.reason,
      refundNote: paid
          ? 'Chờ quản lý chi nhánh duyệt và chuyển khoản về ${request.bankName} · ${request.bankAccountNumber}'
          : null,
    );
    _replace(cancelled);
    if (paid) {
      final back = current.total ~/ 10000;
      _points = max(0, _points - back);
      _history.insert(
        0,
        LoyaltyEntry(
          points: -back,
          note: 'Hủy đơn ${current.shortCode}',
          at: _clock(),
        ),
      );
    }
    if (current.voucherCode != null && !paid) {
      _usedVoucherCodes.remove(current.voucherCode!.toUpperCase());
    }
    return cancelled;
  });

  @override
  Future<void> rate(CustomerOrder order, int stars, String comment) =>
      _later(() {
        final current = _orders.firstWhere(
          (o) => o.id == order.id,
          orElse: () => order,
        );
        _replace(current.copyWith(rated: true));
      });

  // ---------------------------------------------------------------- vouchers and points
  int _voucherDiscount(String code, int amount) {
    final upper = code.trim().toUpperCase();
    if (_usedVoucherCodes.contains(upper)) {
      throw const CustomerException('Mã này đã được dùng.');
    }
    final voucher = _vouchers.where((v) => v.code == upper).firstOrNull;
    if (voucher == null) {
      throw const CustomerException('Mã không đúng hoặc đã hết hạn.');
    }
    if (amount < voucher.minOrder) {
      throw CustomerException(
        'Đơn từ ${voucher.minOrder}đ mới dùng được mã này.',
      );
    }
    return voucher.discountFor(amount);
  }

  @override
  Future<int> validateVoucher(String code, int orderAmount) =>
      _later(() => _voucherDiscount(code, orderAmount));

  @override
  Future<LoyaltySummary> loyalty() => _later(() {
    final tier = _lifetimePoints >= 5000
        ? LoyaltyTier.gold
        : _lifetimePoints >= 1000
        ? LoyaltyTier.silver
        : LoyaltyTier.member;
    return LoyaltySummary(
      points: _points,
      tier: tier,
      pointsToNextTier: switch (tier) {
        LoyaltyTier.member => 1000 - _lifetimePoints,
        LoyaltyTier.silver => 5000 - _lifetimePoints,
        LoyaltyTier.gold => null,
      },
      minPointsToRedeem: 50,
      redeemValuePerPoint: 100,
      amountPerPoint: 10000,
      history: List.unmodifiable(_history),
    );
  });

  @override
  Future<List<CustomerVoucher>> myVouchers() => _later(
    () => _vouchers.where((v) => !_usedVoucherCodes.contains(v.code)).toList(),
  );

  @override
  Future<CustomerVoucher> redeem() => _later(() {
    if (_points < 50) {
      throw const CustomerException('Cần ít nhất 50 điểm để đổi voucher.');
    }
    final used = _points;
    _points = 0;
    _history.insert(
      0,
      LoyaltyEntry(
        points: -used,
        note: 'Đổi voucher giảm ${used * 100}đ',
        at: _clock(),
      ),
    );
    final voucher = CustomerVoucher(
      id: 'v-${_code()}',
      code: 'DIEM${_code()}',
      percent: false,
      value: used * 100,
      minOrder: 0,
      expiresAt: _clock().add(const Duration(days: 90)),
    );
    _vouchers.insert(0, voucher);
    return voucher;
  });

  @override
  Future<List<HuntVoucher>> hunts() => _later(() => List.unmodifiable(_hunts));

  @override
  Future<CustomerVoucher> claimHunt(HuntVoucher hunt) => _later(() {
    if (!hunt.claimable) {
      throw const CustomerException('Bạn chưa đủ số đơn để nhận voucher này.');
    }
    final i = _hunts.indexWhere((h) => h.id == hunt.id);
    _hunts[i] = HuntVoucher(
      id: hunt.id,
      title: hunt.title,
      requiredOrders: hunt.requiredOrders,
      minPerOrder: hunt.minPerOrder,
      ordersDone: hunt.ordersDone,
      claimed: true,
    );
    final voucher = CustomerVoucher(
      id: 'v-${_code()}',
      code: 'SAN${_code()}',
      percent: false,
      value: 30000,
      minOrder: 0,
      expiresAt: _clock().add(const Duration(days: 30)),
    );
    _vouchers.insert(0, voucher);
    return voucher;
  });

  // ---------------------------------------------------------------- notifications
  @override
  Future<List<CustomerNotification>> notifications() =>
      _later(() => List.unmodifiable(_notifications));

  @override
  Future<void> markAllRead() => _later(() {
    for (var i = 0; i < _notifications.length; i++) {
      final n = _notifications[i];
      _notifications[i] = CustomerNotification(
        id: n.id,
        title: n.title,
        body: n.body,
        at: n.at,
        read: true,
      );
    }
  });
}
