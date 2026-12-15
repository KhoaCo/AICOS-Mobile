import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/customer_receipt.dart';
import '../models/main_operations.dart';
import '../models/main_settlement.dart';
import '../repositories/customer_receipt_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../services/main_backend_client.dart';
import '../services/takeaway_receipt_document.dart';
import 'desktop_takeaway_controller.dart' show isCounterNote;

/// Which orders the list asks the Backend for.
enum OrdersFilter {
  all('Tất cả', null),
  dineIn('Tại bàn', 'DineIn'),
  takeaway('Mang về', 'Takeaway');

  const OrdersFilter(this.label, this.type);
  final String label;
  final String? type;
}

/// Which loaded orders the list shows by how they stand with payment.
enum OrdersPay {
  all('Tất cả'),
  paid('Đã thanh toán'),
  unpaid('Chờ thanh toán');

  const OrdersPay(this.label);
  final String label;

  bool matches(MainOrder o) => switch (this) {
    all => true,
    paid => o.paymentStatus == 'Paid',
    unpaid =>
      !o.isVoid &&
          (o.paymentStatus == 'Unpaid' || o.paymentStatus == 'PartiallyPaid'),
  };
}

/// Which loaded orders the list shows by the day they were taken.
enum OrdersDay {
  all('Tất cả ngày'),
  today('Hôm nay'),
  week('7 ngày qua');

  const OrdersDay(this.label);
  final String label;

  bool matches(MainOrder o, DateTime now) {
    final start = DateTime(now.year, now.month, now.day);
    return switch (this) {
      all => true,
      today => !o.createdAt.isBefore(start),
      week => !o.createdAt.isBefore(start.subtract(const Duration(days: 6))),
    };
  }
}

/// Every order of the branch (the Hóa đơn section): a filtered, paged list with a search over what is loaded, and one order in detail
/// with the Backend's settlement and its payment transactions. Reads only: nothing here changes an order.
class DesktopOrdersController extends ChangeNotifier {
  DesktopOrdersController({
    required this.operations,
    required this.branchId,
    this.onExpired,
  });

  final MainOperationsRepository operations;
  final String branchId;
  final VoidCallback? onExpired;

  /// The Backend returns this many orders per page; a full page means there may be more.
  static const pageSize = 30;

  OrdersFilter filter = OrdersFilter.all;
  OrdersPay pay = OrdersPay.all;
  OrdersDay day = OrdersDay.all;
  String search = '';
  List<MainOrder> orders = const [];
  bool hasMore = false;
  bool loading = false;
  bool loadingMore = false;
  String? error;

  String? selectedId;
  MainOrder? detail;
  MainSettlement? settlement;
  List<JsonObject> payments = const [];
  String? paymentsError;
  bool detailLoading = false;
  String? detailMessage;

  /// Takeaway orders found to be counter orders, and the takeaway orders whose note was already read: the Backend's list carries no
  /// note, so it is read once per order.
  final _counter = <String>{};
  final _noteRead = <String>{};

  /// Whether the order was taken at the counter ("Tại quầy") rather than to take away.
  bool isCounter(MainOrder order) =>
      order.type == 'Takeaway' &&
      (isCounterNote(order.note) || _counter.contains(order.id));

  int _generation = 0;
  int _detailGeneration = 0;
  bool _disposed = false;
  bool _liveBusy = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The loaded orders that match the search (code, table, a drink on it or the pickup name when known) and the day, before the payment filter: what the
  /// counts of the payment chips are taken from.
  List<MainOrder> get scoped {
    final q = search.trim().toLowerCase();
    final now = DateTime.now();
    return [
      for (final o in orders)
        if (day.matches(o, now) &&
            (q.isEmpty ||
                o.code.toLowerCase().contains(q) ||
                (o.tableCode?.toLowerCase().contains(q) ?? false) ||
                (o.note?.toLowerCase().contains(q) ?? false) ||
                o.items.any(
                  (i) => '${i['productName'] ?? ''}'.toLowerCase().contains(q),
                )))
          o,
    ];
  }

  /// What the list shows: [scoped] narrowed by the payment chip.
  List<MainOrder> get shown => [
    for (final o in scoped)
      if (pay.matches(o)) o,
  ];

  void setPay(OrdersPay next) {
    pay = next;
    _notify();
  }

  void setDay(OrdersDay next) {
    day = next;
    _notify();
  }

  String _failure(Object e) {
    if (e is SessionExpiredException) {
      onExpired?.call();
      return 'Phiên đăng nhập đã hết hạn.';
    }
    if (e is MainBackendException) {
      if ({404, 503}.contains(e.statusCode)) {
        return 'Hệ thống chưa cung cấp hoặc chưa bật tính năng này.';
      }
      if (e.statusCode == 403) return 'Tài khoản không đủ quyền xem đơn hàng.';
      return e.message;
    }
    if (e is AuthenticationException) return e.message;
    return 'Chưa tải được danh sách đơn đã xác minh. Kiểm tra kết nối và thử lại.';
  }

  void setFilter(OrdersFilter next) {
    if (filter == next) return;
    filter = next;
    selectedId = null;
    detail = null;
    settlement = null;
    payments = const [];
    _notify();
    unawaited(load());
  }

  void setSearch(String value) {
    search = value;
    _notify();
  }

  List<MainOrder> _checked(List<MainOrder> rows) => [
    for (final o in rows)
      if (o.branchId == null || o.branchId == branchId) o,
  ];

  /// Reads the first page. [quiet] keeps what is on screen while it reads and when it fails.
  Future<void> load({bool quiet = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (!quiet) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final rows = await operations.orders(branchId, type: filter.type);
      if (_disposed || generation != _generation) return;
      orders = _checked(rows);
      hasMore = rows.length >= pageSize;
      error = null;
      unawaited(_readKinds());
      if (selectedId != null) await _readDetail(quiet: true);
    } catch (e) {
      if (!quiet && !_disposed && generation == _generation) {
        error = _failure(e);
      } else if (e is SessionExpiredException) {
        onExpired?.call();
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  /// Reads the note of the takeaway orders not read yet (five at a time) to know which are counter orders; an order that cannot be read
  /// is tried again at the next load.
  Future<void> _readKinds() async {
    final todo = [
      for (final o in orders)
        if (o.type == 'Takeaway' && o.note == null && !_noteRead.contains(o.id))
          o,
    ];
    var found = false;
    for (var i = 0; i < todo.length && !_disposed; i += 5) {
      await Future.wait(
        todo.skip(i).take(5).map((o) async {
          try {
            final full = await operations.order(o.id, resolveActor: false);
            _noteRead.add(o.id);
            if (isCounterNote(full.note) && _counter.add(o.id)) found = true;
          } catch (_) {
            // Shown as takeaway for now; read again at the next load.
          }
        }),
      );
    }
    if (found) _notify();
  }

  /// Reads the next page and appends the orders not already shown.
  Future<void> loadMore() async {
    if (_disposed || loading || loadingMore || !hasMore) return;
    final generation = _generation;
    loadingMore = true;
    _notify();
    try {
      final rows = await operations.orders(
        branchId,
        type: filter.type,
        offset: orders.length,
      );
      if (_disposed || generation != _generation) return;
      final known = {for (final o in orders) o.id};
      orders = [
        ...orders,
        for (final o in _checked(rows))
          if (!known.contains(o.id)) o,
      ];
      hasMore = rows.length >= pageSize;
      unawaited(_readKinds());
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      error = _failure(e);
    } finally {
      loadingMore = false;
      _notify();
    }
  }

  /// A read triggered by the live connection or a wake: replaces the first page when it succeeds, leaves it alone when it fails.
  Future<void> refreshLive() async {
    if (_disposed || loading || loadingMore || _liveBusy) return;
    _liveBusy = true;
    try {
      await load(quiet: true);
    } finally {
      _liveBusy = false;
    }
  }

  void select(String? id) {
    selectedId = id;
    detail = null;
    settlement = null;
    payments = const [];
    paymentsError = null;
    detailMessage = null;
    _notify();
    if (id != null) unawaited(_readDetail());
  }

  Future<void> reloadDetail() => _readDetail();

  Future<void> _readDetail({bool quiet = false}) async {
    final id = selectedId;
    if (id == null || _disposed) return;
    final generation = ++_detailGeneration;
    if (!quiet) {
      detailLoading = true;
      detail = null;
      settlement = null;
      payments = const [];
      paymentsError = null;
      detailMessage = null;
      _notify();
    }
    try {
      final read = await operations.order(id);
      if (read.branchId != null && read.branchId != branchId) {
        throw const FormatException('Đơn không thuộc chi nhánh này.');
      }
      MainSettlement? snapshot;
      try {
        snapshot = await operations.settlement(id, branchId);
      } on MainBackendException {
        snapshot = null; // Extra information: the order still shows.
      }
      List<JsonObject> rows = const [];
      String? rowsError;
      try {
        rows = await operations.payments(id, branchId);
      } on SessionExpiredException {
        rethrow;
      } catch (_) {
        rowsError = 'Chưa tải được giao dịch của đơn này.';
      }
      if (_disposed || generation != _detailGeneration) return;
      detail = read;
      settlement = snapshot;
      payments = rows;
      paymentsError = rowsError;
      detailMessage = null;
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      if (!quiet && !_disposed && generation == _detailGeneration) {
        detailMessage = e is FormatException
            ? 'Đơn chưa được xác minh nên không hiển thị.'
            : _failure(e);
      }
    } finally {
      if (!_disposed && generation == _detailGeneration) {
        detailLoading = false;
        _notify();
      }
    }
  }

  /// The K80 snapshot of a takeaway or counter order, built from what the Backend says right now (the order, its settlement and the
  /// payment it recorded). Reads only: it never calls the Backend's receipt endpoint, which counts a print. A table order has no receipt of
  /// its own (the bill belongs to the session), so it is refused here.
  Future<CustomerReceipt> loadReceipt(MainOrder order) async {
    if (order.type != 'Takeaway') {
      throw const AuthenticationException(
        'Đơn tại bàn in bill của phiên ở chi tiết bàn (Sơ đồ bàn).',
      );
    }
    final read = await operations.order(order.id);
    if (read.branchId != null && read.branchId != branchId) {
      throw const FormatException('Đơn không thuộc chi nhánh này.');
    }
    final settlement = await operations.settlement(order.id, branchId);
    final payments = await _withCashierNames(
      await operations.payments(order.id, branchId),
    );
    final store = await loadReceiptStore(operations.identity, branchId);
    return TakeawayReceiptDocument(
      read,
      payments,
      settlement,
      paid: read.paymentStatus == 'Paid',
      store: store,
      staffName: operations.identity.user?.fullName,
    ).receipt;
  }

  /// The Payments list names the person who took the money as `cashierUserId` (older rows or other contracts say `cashierId`).
  String? _cashierId(JsonObject row) {
    final id = row['cashierUserId'] ?? row['cashierId'];
    return id is String && id.isNotEmpty ? id : null;
  }

  /// The payment list carries the cashier's id, not the name; the name is read from the staff directory so the receipt can say
  /// who took the money. A name that cannot be read stays empty (the receipt then says it is not verified) and is never invented.
  Future<List<JsonObject>> _withCashierNames(List<JsonObject> rows) async {
    final missing = <String>{
      for (final r in rows)
        if (r['status'] == 'Succeeded' &&
            (r['cashierName'] as String?)?.trim().isNotEmpty != true &&
            _cashierId(r) != null)
          _cashierId(r)!,
    };
    if (missing.isEmpty) return rows;
    final names = await operations.actors.names(missing);
    return [
      for (final r in rows)
        if (names[_cashierId(r)] case final name?)
          {...r, 'cashierName': name}
        else
          r,
    ];
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
