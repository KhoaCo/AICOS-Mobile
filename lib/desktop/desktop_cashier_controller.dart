import 'dart:async';

import 'package:flutter/foundation.dart';

import '../config/main_backend_config.dart';
import '../controllers/cashier_dashboard_controller.dart';
import '../models/authentication_models.dart';
import '../models/customer_receipt.dart';
import '../models/main_operations.dart';
import '../models/product_sales.dart';
import '../models/session_backend_bill.dart';
import '../models/session_close_eligibility.dart';
import '../repositories/customer_receipt_repository.dart';
import '../repositories/main_cashier_dashboard_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/main_product_catalog_repository.dart';
import '../repositories/main_session_bill_repository.dart';
import '../repositories/main_workforce_repository.dart';
import '../services/main_backend_client.dart';
import '../services/session_estimate_document.dart';
import '../services/session_paid_invoice_document.dart';
import 'desktop_order_controller.dart';
import '../widgets/desktop/cashier_home_view.dart' show HomeOrderFilter;
import 'desktop_orders_controller.dart';
import 'desktop_payment_controller.dart';
import 'desktop_reports_controller.dart';
import 'desktop_payslips_controller.dart';
import 'desktop_schedule_controller.dart';
import 'desktop_shifts_controller.dart';
import 'desktop_table_transfer_controller.dart';
import 'desktop_takeaway_controller.dart';
import 'desktop_work_board_controller.dart';
import 'receipts/desktop_receipt_printer.dart';
import 'receipts/receipt_files.dart';
import 'recovery_journal.dart';
import 'transaction_owners.dart';
import 'table_state.dart';

enum CashierSection {
  home('Trang chủ'),
  tables('Sơ đồ bàn'),
  order('Bán hàng'),
  takeaway('Đơn hàng'),
  orders('Hóa đơn'),
  shifts('Ca thu ngân'),
  schedule('Đăng ký ca'),
  payslips('Bảng lương'),
  reports('Báo cáo'),
  transactions('Lịch sử giao dịch'),
  notifications('Thông báo'),
  settings('Cài đặt');

  const CashierSection(this.label);
  final String label;
}

/// The Cashier workspace on the real Backend, read-only (D4a): the dashboard (shift, confirmed collections, pending bills, activity — the
/// controller the phone app already uses) and the table map with the bill of the selected table. Nothing here creates an order, a Bill or a
/// payment; every call is a GET. Selection, section and the data live above the layout, so a resize keeps them.
class DesktopCashierController extends ChangeNotifier {
  DesktopCashierController({
    required this.operations,
    required this.branchId,
    required this.journal,
    this.onExpired,
    bool? paymentsEnabled,
    this.receiptPrinter = const UnavailableReceiptPrinter(),
    this.receiptFiles = const DocumentsReceiptSaver(),
  }) : dashboard = CashierDashboardController(
         MainCashierDashboardRepository(operations, branchId),
         onExpired: onExpired,
       ) {
    dashboard.addListener(_notify);
    journal.addListener(_notify);
    order = DesktopOrderController(
      operations: operations,
      branchId: branchId,
      catalog: MainProductCatalogRepository(operations.identity, branchId),
      journal: journal,
      onExpired: onExpired,
      // The order is saved: the tables, the session's amount and the bill of the table are read again.
      onOrdered: () => unawaited(load()),
    )..addListener(_notify);
    takeaway = DesktopTakeawayController(
      operations: operations,
      branchId: branchId,
      onExpired: onExpired,
      // A payOS QR was paid: the order, the totals and the shift are read again, like after cash.
      onPaid: () => unawaited(load()),
    )..addListener(_notify);
    history = DesktopOrdersController(
      operations: operations,
      branchId: branchId,
      onExpired: onExpired,
    )..addListener(_notify);
    board = DesktopWorkBoardController(
      DesktopOrdersController(
        operations: operations,
        branchId: branchId,
        onExpired: onExpired,
      )..day = OrdersDay.today,
    )..addListener(_notify);
    schedule = DesktopScheduleController(
      repository: MainWorkforceRepository(operations.identity, branchId),
      onExpired: onExpired,
    )..addListener(_notify);
    payslips = DesktopPayslipsController(
      repository: MainWorkforceRepository(operations.identity, branchId),
      onExpired: onExpired,
    )..addListener(_notify);
    shifts = DesktopShiftsController(
      repository: dashboard.repository.shifts,
      onExpired: onExpired,
    )..addListener(_notify);
    reports = DesktopReportsController(
      read: dashboard.repository.collections,
      readSales: (period) async {
        final result = await operations.ordersInRange(
          branchId,
          first: period.first,
          last: period.last,
        );
        return ProductSales.fromOrders(result.orders, partial: result.partial);
      },
      onExpired: onExpired,
    )..addListener(_notify);
    dashboard.addListener(() => shifts.followCurrent(dashboard.currentShift));
    owners = TransactionOwners(
      known: () => shifts.shifts,
      readShift: shifts.repository.detail,
      readName: (id) async => (await operations.actors.names([id]))[id],
    )..addListener(_notify);
    reports.addListener(() => unawaited(owners.watch(reports.selected)));
    notifications = DesktopNotificationsController(
      // The 100 newest (the Backend's limit), so the day filter reaches back further than one screen.
      read: () => operations.notifications(pageSize: 100),
      markRead: operations.markNotificationRead,
      markAllRead: operations.markAllNotificationsRead,
      onExpired: onExpired,
    )..addListener(_notify);
    payments = DesktopPaymentController(
      operations: operations,
      branchId: branchId,
      shifts: dashboard.repository.shifts,
      journal: journal,
      enabled: paymentsEnabled ?? MainBackendConfig.desktopPayments,
      onExpired: onExpired,
      // Money moved or a pending command was settled: bill, tables, shift and totals are read again.
      onChanged: () => unawaited(load()),
    )..addListener(_notify);
    transfer = DesktopTableTransferController(this)..addListener(_notify);
  }

  final MainOperationsRepository operations;
  final String branchId;

  /// Commands without an answer, kept on disk: what a restart still has to settle.
  final RecoveryJournal journal;
  final VoidCallback? onExpired;
  final CashierDashboardController dashboard;

  /// The printing adapter (none on a default Windows build). Previewing and copying work without one.
  final DesktopReceiptPrinter receiptPrinter;

  /// Where a receipt saved as a PDF file goes.
  final ReceiptFileSaver receiptFiles;

  /// Ordering at the selected table (the cart, the send and its lock).
  late final DesktopOrderController order;

  /// Takeaway orders: the list, one order in detail, handing the drinks over.
  late final DesktopTakeawayController takeaway;

  /// Every order of the branch: list, search, detail with payments.
  late final DesktopOrdersController history;

  /// The Đơn hàng page: the orders of the branch for the people working them (a list of its own, today's by default).
  late final DesktopWorkBoardController board;

  /// Shift history with the transactions of one shift.
  late final DesktopShiftsController shifts;

  /// Lịch làm: the employee's shifts of a week and the replacement shifts (the Backend's workforce service).
  late final DesktopScheduleController schedule;

  /// Bảng lương: the employee's payslips and salary account (the Backend's workforce service).
  late final DesktopPayslipsController payslips;

  /// Who took the transaction open on the history page.
  late final TransactionOwners owners;

  /// Confirmed collections over a range of days (read only).
  late final DesktopReportsController reports;

  /// The Backend's staff notifications (read only).
  late final DesktopNotificationsController notifications;

  /// Cash collection and cashier shifts (off unless the build enables them).
  late final DesktopPaymentController payments;

  /// Moving the session of the selected table to a free table.
  late final DesktopTableTransferController transfer;

  CashierSection section = CashierSection.home;

  /// The filter of the orders table on the home screen.
  HomeOrderFilter homeFilter = HomeOrderFilter.all;

  void setHomeFilter(HomeOrderFilter next) {
    if (homeFilter == next) return;
    homeFilter = next;
    _notify();
  }

  List<MainTableArea> areas = const [];
  List<MainTableSession> sessions = const [];
  bool tablesLoading = false;
  String? tablesError;

  String? selectedTableId;

  /// Sơ đồ bàn: the area tab, the map style and the tab of the detail. They live here so a resize (which swaps the layout) keeps them.
  String? _areaId;
  TableMapMode mapMode = TableMapMode.plan;
  TableDetailTab detailTab = TableDetailTab.overview;

  /// Sessions whose bill the Backend said is paid, as far as this run has read (the session list itself does not say).
  final Set<String> _paidSessionIds = {};
  SessionBackendBill? bill;
  bool billLoading = false;

  /// The orders of the selected table's open session (what was ordered, in what state), and whether the Backend lets the session end.
  List<MainOrder> sessionOrders = const [];
  String? ordersError;

  /// The Backend holds the bill of the selected table's session (collection started, paid, or a cancellation waiting): no more drinks, no
  /// discount change until it is settled. It answers 409 `billing.session_frozen` to those, so the screen does not offer them.
  bool sessionLocked = false;
  SessionCloseEligibility? eligibility;

  bool serving = false;
  String? serveNotice;
  String? serveProblem;
  bool closing = false;
  String? closeNotice;
  String? closeProblem;

  /// Why there is no bill to show for the selected table (no session, nothing ordered yet, Backend without billing, failure).
  String? billMessage;

  /// The session the Backend last answered "nothing to bill" for (every round was paid on its own, so no bill exists).
  String? _emptyBillSessionId;
  int _billGeneration = 0;
  int _tablesGeneration = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Notifications the Backend lists as not read yet (the badge of the bell).
  int get unreadNotifications =>
      notifications.items.where((n) => n['isRead'] != true).length;

  Iterable<MainDiningTable> get tables => areas.expand((a) => a.tables);

  MainDiningTable? get selectedTable =>
      tables.where((t) => t.id == selectedTableId).firstOrNull;

  MainTableSession? sessionOf(MainDiningTable table) =>
      sessions.where((s) => s.tableId == table.id).firstOrNull;

  /// The area tab in use: the chosen one while it exists, else the first.
  MainTableArea? get activeArea =>
      areas.where((a) => a.id == _areaId).firstOrNull ?? areas.firstOrNull;

  void selectArea(String id) {
    if (_areaId == id) return;
    _areaId = id;
    _notify();
  }

  void setMapMode(TableMapMode next) {
    if (mapMode == next) return;
    mapMode = next;
    _notify();
  }

  void setDetailTab(TableDetailTab next) {
    if (detailTab == next) return;
    detailTab = next;
    _notify();
  }

  /// Tables that have guests (an open session, or the Backend says occupied) among those that can take orders.
  int get openTableCount => tables.where(hasGuests).length;

  /// Tables that can take orders.
  int get serviceTableCount => tables.where((t) => t.canOrder).length;

  /// Whether guests are at the table: its session still has an order, or (with no session read) the Backend says occupied. A session
  /// whose orders were all cancelled stays open on the Backend, but nobody is being served, so the table counts as empty.
  bool hasGuests(MainDiningTable t) {
    if (!t.canOrder) return false;
    final session = sessionOf(t);
    return session == null ? t.status == 'Occupied' : !session.hasNoOrders;
  }

  /// What the table looks like now. "Đã thanh toán" is only known for sessions whose bill was read as paid in this run.
  TableState stateOf(MainDiningTable table) {
    if (!table.canOrder) return TableState.outOfService;
    final session = sessionOf(table);
    if (session == null) {
      return table.status == 'Occupied' ? TableState.occupied : TableState.free;
    }
    if (session.hasNoOrders) return TableState.free;
    if (_paidSessionIds.contains(session.id)) return TableState.paid;
    return session.due > 0 ? TableState.unpaid : TableState.occupied;
  }

  Future<void> load() async {
    await Future.wait([
      dashboard.load(),
      loadTables(),
      // The takeaway list is only read while it is on screen (an order or a payment just changed it).
      if (section == CashierSection.takeaway) ...[
        takeaway.load(quiet: true),
        board.source.load(quiet: board.source.orders.isNotEmpty),
      ],
      if (section == CashierSection.orders || section == CashierSection.home)
        history.load(quiet: history.orders.isNotEmpty),
      if (section == CashierSection.schedule) schedule.load(quiet: true),
      if (section == CashierSection.payslips) payslips.load(quiet: true),
      if (section == CashierSection.shifts) ...[
        shifts.load(quiet: true),
        shifts.followCurrent(dashboard.currentShift, force: true),
      ],
      // The report and the transaction history read the same range.
      if (section == CashierSection.reports ||
          section == CashierSection.transactions)
        reports.load(quiet: true),
      // The bell's badge is always current.
      notifications.load(quiet: true),
    ]);
  }

  /// Opens one order on the Đơn hàng page. A takeaway order also has its settlement and hand-over read ([takeaway] says so when the
  /// order is not on the page's list yet).
  void selectWorkOrder(String? id, {bool? takeaway}) {
    board.select(id);
    final isTakeaway = takeaway ?? board.byId(id)?.type == 'Takeaway';
    this.takeaway.select(isTakeaway ? id : null);
  }

  void showSection(CashierSection next) {
    if (section == next) return;
    section = next;
    if (next == CashierSection.order) unawaited(order.loadMenu());
    if (next == CashierSection.takeaway) {
      unawaited(takeaway.load());
      unawaited(board.source.load(quiet: board.source.orders.isNotEmpty));
    }
    if (next == CashierSection.orders) unawaited(history.load());
    if (next == CashierSection.home) {
      unawaited(history.load(quiet: history.orders.isNotEmpty));
    }
    if (next == CashierSection.schedule) unawaited(schedule.load());
    if (next == CashierSection.payslips) {
      unawaited(payslips.load(quiet: payslips.loaded));
    }
    if (next == CashierSection.shifts) {
      unawaited(shifts.load());
      unawaited(shifts.followCurrent(dashboard.currentShift, force: true));
    }
    if (next == CashierSection.reports || next == CashierSection.transactions) {
      reports.compare = next == CashierSection.reports;
      unawaited(reports.load());
    }
    // The history names the shift and cashier of a transaction from the shifts the app has read.
    if (next == CashierSection.transactions) {
      unawaited(shifts.load(quiet: shifts.shifts.isNotEmpty));
    }
    if (next == CashierSection.notifications) unawaited(notifications.load());
    _notify();
  }

  /// Starts (or continues) a takeaway order and opens the ordering section. False when the cart holds lines for a table (the caller asks,
  /// then calls [order.clearCart] and this again) or when a takeaway order from before is still waiting for an answer.
  bool startTakeawayOrder({bool atCounter = false}) {
    if (order.locked && !order.takeaway) return false;
    if (order.pendingForTakeaway() != null) return false;
    if (!order.startTakeaway(atCounter: atCounter)) return false;
    section = CashierSection.order;
    unawaited(order.loadMenu());
    _notify();
    return true;
  }

  /// Starts (or continues) an order for [table] and opens the ordering section. False when the cart holds lines for another table: the
  /// caller asks the cashier, then calls [order.clearCart] and this again.
  bool startOrder(MainDiningTable table) {
    if (order.locked && order.table?.id != table.id) return false;
    // An order for this table that has no answer (even from a previous run) must be settled first: a new one could double it.
    if (order.pendingFor(table) != null) return false;
    if (!order.target(table, session: sessionOf(table)?.id)) return false;
    // The sales page shows that table's session and orders: select it so its bill and orders are read.
    if (selectedTableId != table.id) selectTable(table.id);
    section = CashierSection.order;
    unawaited(order.loadMenu());
    _notify();
    return true;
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
      if (e.statusCode == 403) {
        return 'Tài khoản không đủ quyền xem dữ liệu này.';
      }
      return e.message;
    }
    // A refusal the app raised itself (account or branch not allowed) carries its own reason.
    if (e is AuthenticationException) return e.message;
    return 'Chưa tải được dữ liệu đã xác minh. Kiểm tra kết nối và thử lại.';
  }

  Future<void> loadTables() async {
    if (_disposed) return;
    final generation = ++_tablesGeneration;
    tablesLoading = true;
    tablesError = null;
    _notify();
    try {
      final user = operations.identity.user;
      if (user?.canOperateCounter != true ||
          user?.mustChangePassword != false) {
        throw const AuthenticationException(
          'Tài khoản không được xem thu ngân tại chi nhánh này.',
        );
      }
      final result = await Future.wait<Object>([
        operations.floorPlan(branchId),
        operations.sessions(branchId),
      ]);
      if (_disposed || generation != _tablesGeneration) return;
      areas = result[0] as List<MainTableArea>;
      sessions = result[1] as List<MainTableSession>;
      if (selectedTableId != null && selectedTable == null) {
        selectedTableId = null;
        bill = null;
        billMessage = null;
      }
    } catch (e) {
      if (!_disposed && generation == _tablesGeneration) {
        tablesError = e is AuthenticationException && e is! MainBackendException
            ? e.message
            : _failure(e);
      }
    } finally {
      if (!_disposed && generation == _tablesGeneration) {
        tablesLoading = false;
        _notify();
      }
    }
    // The selected table's bill follows the fresh session list.
    if (selectedTableId != null && tablesError == null) await _readBill();
  }

  void selectTable(String? id) {
    if (id != selectedTableId) detailTab = TableDetailTab.overview;
    selectedTableId = id;
    // The map shows the area of the table that was picked (from the home screen, a notification or an order).
    final picked = tables.where((t) => t.id == id).firstOrNull;
    if (picked != null) _areaId = picked.areaId;
    bill = null;
    billMessage = null;
    _notify();
    if (id != null) unawaited(_readBill());
  }

  /// Reads the bill and the orders again and drops the payment message left from an earlier try, so the screen shows the Backend as it is now.
  Future<void> reloadBill() async {
    payments.dismissBill();
    await _readBill();
  }

  Future<SessionBackendBill> _fetchBill(MainTableSession session) async {
    final read = SessionBackendBill.fromJson(
      jsonObject(
        await operations.identity.request(
          'GET',
          '/api/v1/payments/bills?sessionId=${Uri.encodeQueryComponent(session.id)}',
        ),
      ),
    );
    if (read.sessionId != session.id ||
        read.branchId != branchId ||
        read.quote['tableId'] != session.tableId) {
      throw const FormatException('Bill không thuộc phiên hoặc chi nhánh.');
    }
    return read;
  }

  /// The K80 snapshot of a table's bill, built from what the Backend says right now: the paid invoice (verified payment proof) when the
  /// bill is paid, otherwise an estimate that carries the Backend's own pay-by-QR (only a valid bank QR for exactly this total) or the
  /// branch's fixed QR. Reads only: it creates no Bill, payment, QR or print job.
  Future<CustomerReceipt> loadReceipt(MainDiningTable table) async {
    final session = sessionOf(table);
    if (session == null) {
      throw const AuthenticationException(
        'Bàn chưa có phiên nên chưa có bill.',
      );
    }
    final bill = await _fetchBill(session);
    final store = await loadReceiptStore(operations.identity, branchId);
    final shown = table.presentation(session: session);
    if (bill.paid) {
      final invoice = SessionBackendBill.fromJson(
        jsonObject(
          await operations.identity.request(
            'GET',
            '/api/v1/payments/bills/${bill.id}/invoice',
          ),
        ),
      );
      if (!invoice.paid ||
          invoice.sessionId != session.id ||
          invoice.branchId != branchId) {
        throw const FormatException(
          'Hệ thống chưa xác nhận hóa đơn đã thanh toán.',
        );
      }
      final cashier = invoice.payment?.cashierId;
      final name = cashier == null
          ? null
          : (await operations.actors.names([cashier]))[cashier];
      return SessionPaidInvoiceDocument(
        invoice,
        cashierName: name,
        store: store,
        table: shown,
      ).receipt;
    }
    final bank = bill.payment?.verifiedBankQr;
    final fixed = bank == null
        ? await payments.transferQr(bill, table.code)
        : null;
    return SessionEstimateDocument(
      table: shown,
      lines: bill.displayLines(shown),
      amounts: bill.amounts,
      preparedAt: DateTime.now(),
      branchName: store.name,
      staffName: operations.identity.user?.fullName,
      store: store,
      bankQrPayload: bank,
      bankQrExpiresAt: bank == null ? null : bill.payment?.expiresAt,
      transferQrPayload: fixed?.payload,
      transferQrContent: fixed?.content,
    ).receipt;
  }

  bool _liveBusy = false;

  /// A read triggered by the live connection, the safety poll, a wake or a return to the window: tables, sessions and the selected
  /// table's bill are replaced when the read succeeds and left alone when it fails. The dashboard (which blanks while it loads) is only
  /// read again when a payment or a bill request arrives and the home screen is showing. Reads only.
  Future<void> refreshLive(Set<String> events) async {
    if (_disposed) return;
    if (section == CashierSection.takeaway) {
      unawaited(takeaway.refreshLive());
      unawaited(board.source.refreshLive());
    }
    if (section == CashierSection.orders || section == CashierSection.home) {
      unawaited(history.refreshLive());
    }
    unawaited(notifications.load(quiet: true));
    if (tablesLoading || _liveBusy) return;
    _liveBusy = true;
    try {
      final result = await Future.wait<Object>([
        operations.floorPlan(branchId),
        operations.sessions(branchId),
      ]);
      if (_disposed) return;
      areas = result[0] as List<MainTableArea>;
      sessions = result[1] as List<MainTableSession>;
      if (selectedTableId != null && selectedTable == null) {
        selectedTableId = null;
        bill = null;
        billMessage = null;
      }
      _notify();
      if (selectedTableId != null) await _readBill(quiet: true);
      if (section == CashierSection.home &&
          events.any({'PaymentSucceeded', 'TableBillRequested'}.contains)) {
        await dashboard.load();
      }
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      // Keep what is on screen.
    } finally {
      _liveBusy = false;
    }
  }

  /// Reads the bill of the selected table's open session. A GET only; a table without a session or without orders simply has no bill.
  Future<void> _readBill({bool quiet = false}) async {
    final table = selectedTable;
    if (table == null || _disposed) return;
    final session = sessionOf(table);
    final generation = ++_billGeneration;
    if (!quiet || session == null) {
      bill = null;
      billMessage = null;
    }
    if (session == null) {
      sessionOrders = const [];
      sessionLocked = false;
      eligibility = null;
      ordersError = null;
      billLoading = false;
      billMessage = table.canOrder
          ? 'Bàn chưa có phiên gọi món, chưa có bill.'
          : 'Bàn đang ngừng phục vụ.';
      _notify();
      return;
    }
    if (!quiet) {
      billLoading = true;
      _notify();
    }
    try {
      final read = SessionBackendBill.fromJson(
        jsonObject(
          await operations.identity.request(
            'GET',
            '/api/v1/payments/bills?sessionId=${Uri.encodeQueryComponent(session.id)}',
          ),
        ),
      );
      if (read.sessionId != session.id ||
          read.branchId != branchId ||
          read.quote['tableId'] != session.tableId) {
        throw const FormatException(
          'Bill không thuộc phiên hoặc chi nhánh đã chọn.',
        );
      }
      if (generation == _billGeneration && !_disposed) {
        bill = read;
        billMessage = null;
        _emptyBillSessionId = null;
        read.paid
            ? _paidSessionIds.add(session.id)
            : _paidSessionIds.remove(session.id);
      }
    } on MainBackendException catch (e) {
      if (quiet && e.errorCode != 'billing.empty') return;
      if (generation == _billGeneration && !_disposed) {
        bill = null;
        _emptyBillSessionId = e.errorCode == 'billing.empty'
            ? session.id
            : null;
        billMessage = e.errorCode == 'billing.empty'
            ? 'Phiên này chưa có món nào để tính bill.'
            : _failure(e);
      }
    } on FormatException {
      if (quiet) return;
      if (generation == _billGeneration && !_disposed) {
        billMessage = 'Bill chưa được xác minh nên không hiển thị.';
      }
    } catch (e) {
      if (quiet) return;
      if (generation == _billGeneration && !_disposed) {
        billMessage = _failure(e);
      }
    } finally {
      if (generation == _billGeneration && !_disposed) {
        billLoading = false;
        _notify();
      }
    }
    await _readSessionExtras(table, session, generation, quiet: quiet);
  }

  /// The orders of the session and the Backend's answer on closing it. Both are extra information next to the bill: when a read fails the
  /// bill still shows (a quiet read keeps what is on screen).
  Future<void> _readSessionExtras(
    MainDiningTable table,
    MainTableSession session,
    int generation, {
    required bool quiet,
  }) async {
    List<MainOrder>? orders;
    String? failure;
    var locked = false;
    SessionCloseEligibility? close;
    try {
      // The order list of the Backend carries no session, so the session's own bill names its orders (as the phone does); each is then
      // read for its state and items.
      final sessionBill = await operations.bill(session.id);
      if (sessionBill['sessionId'] != session.id) {
        throw const FormatException('Hóa đơn phiên không khớp.');
      }
      locked = sessionBill['checkoutLocked'] == true;
      final rounds = jsonObjects(sessionBill['orders'] ?? []);
      final read = <MainOrder>[];
      var missing = 0;
      for (var i = 0; i < rounds.length; i += 5) {
        await Future.wait(
          rounds.skip(i).take(5).map((round) async {
            try {
              final order = await operations.order(
                round['orderId'] as String,
                resolveActor: false,
              );
              if (order.tableId == table.id &&
                  (order.branchId == null || order.branchId == branchId)) {
                read.add(order);
              } else {
                missing++;
              }
            } on SessionExpiredException {
              rethrow;
            } catch (_) {
              missing++;
            }
          }),
        );
      }
      read.sort((a, b) => a.createdAt.compareTo(b.createdAt));
      orders = read;
      if (missing > 0) {
        failure = 'Chưa tải đủ ${rounds.length} đơn của bàn (thiếu $missing).';
      }
    } on SessionExpiredException {
      onExpired?.call();
      return;
    } catch (_) {
      failure = 'Chưa tải được danh sách đơn của bàn.';
    }
    try {
      close = await operations.closeEligibility(session.id, branchId);
    } on SessionExpiredException {
      onExpired?.call();
      return;
    } catch (_) {
      close = null;
    }
    if (_disposed || generation != _billGeneration) return;
    if (orders != null) {
      sessionOrders = orders;
      sessionLocked = locked;
      ordersError = failure;
    } else if (!quiet) {
      sessionOrders = const [];
      sessionLocked = false;
      ordersError = failure;
    }
    eligibility = close;
    _notify();
  }

  void dismissServe() {
    serveNotice = null;
    serveProblem = null;
    _notify();
  }

  void dismissClose() {
    closeNotice = null;
    closeProblem = null;
    _notify();
  }

  /// Hands the drinks of one table order over. The Backend decides whether it is ready; the orders are read again afterwards, so the screen
  /// shows what the Backend now says. A lost answer is settled by that read (an order that now shows as delivered was recorded).
  Future<bool> serveOrder(MainOrder order) async {
    if (serving || !order.canDeliver) return false;
    serving = true;
    serveNotice = null;
    serveProblem = null;
    _notify();
    var ok = false;
    try {
      await operations.deliver(order.id);
      ok = true;
      serveNotice = 'Đã giao món của đơn ${order.code}.';
    } on SessionExpiredException {
      onExpired?.call();
    } on MainBackendException catch (e) {
      final code = e.statusCode;
      final definite = code != null && code < 500 && code != 408 && code != 429;
      serveProblem = definite
          ? (code == 409
                ? 'Đơn đã thay đổi hoặc đã được giao. Đã tải lại; kiểm tra đơn.'
                : e.message)
          : 'Chưa nhận được phản hồi từ hệ thống. Đã đọc lại đơn để xem việc giao món có được ghi nhận không.';
    } on AuthenticationException catch (e) {
      serveProblem = e.message;
    } catch (_) {
      serveProblem =
          'Chưa nhận được phản hồi từ hệ thống. Đã đọc lại đơn để xem việc giao món có được ghi nhận không.';
    }
    try {
      await _readBill(quiet: true);
      final now = sessionOrders.where((o) => o.id == order.id).firstOrNull;
      if (!ok && now?.deliveredAt != null) {
        serveProblem = null;
        serveNotice =
            'Hệ thống cho thấy đơn ${order.code} đã được giao món (phản hồi bị mất nhưng việc giao đã được ghi nhận).';
        ok = true;
      }
    } finally {
      serving = false;
      _notify();
    }
    return ok;
  }

  /// The Backend says this session has nothing left to bill and its own close answer lets it end. This is the case when every round
  /// was paid on its own (online on the phone): no bill exists, so the bill-based close does not apply.
  bool canCloseWithoutBill(MainDiningTable table) {
    final session = sessionOf(table);
    return session != null &&
        bill == null &&
        _emptyBillSessionId == session.id &&
        eligibility?.sessionId == session.id &&
        eligibility?.canClose == true &&
        !closing &&
        !serving;
  }

  /// Ends the table's session. It needs a bill the Backend says is paid and the Backend's own "can close" answer; nothing is taken from
  /// the screen. The same session bill repository as on the phone does the checks and the verification afterwards (both services must
  /// say closed). Closing again is harmless, so a lost answer is settled by reading and, if the session is still open, pressing again.
  Future<bool> closeSession(MainDiningTable table) async {
    final session = sessionOf(table);
    if (closing || session == null) return false;
    final withoutBill = canCloseWithoutBill(table);
    closing = true;
    closeNotice = null;
    closeProblem = null;
    _notify();
    var ok = false;
    final repo = MainSessionBillRepository(operations, session.id, branchId);
    try {
      if (withoutBill) {
        await repo.closeWithoutBill();
      } else {
        await repo.refresh();
        if (!repo.closedConfirmed) {
          if (!repo.canClose) {
            closeProblem =
                repo.eligibility != null && !repo.eligibility!.canClose
                ? 'Chưa đóng được phiên: ${repo.eligibility!.labels.join(' ')}'
                : 'Hệ thống chưa xác nhận đủ thanh toán và phục vụ để đóng phiên.';
          } else {
            await repo.close();
          }
        }
      }
      ok = repo.closedConfirmed;
    } on SessionExpiredException {
      onExpired?.call();
    } on MainBackendException catch (e) {
      // A refusal is an answer; no answer (network, timeout, 5xx) leaves it to the read below.
      final code = e.statusCode;
      final definite = code != null && code < 500 && code != 408 && code != 429;
      closeProblem = definite ? e.message : null;
    } on AuthenticationException catch (e) {
      closeProblem = e.message;
    } catch (_) {
      closeProblem = null;
    }
    if (!ok && closeProblem == null) {
      // No definite answer: look at what the Backend says now.
      final check = MainSessionBillRepository(operations, session.id, branchId);
      try {
        if (withoutBill) {
          ok = await check.sessionClosed();
        } else {
          await check.refresh();
          ok = check.closedConfirmed;
        }
        closeProblem = ok
            ? null
            : 'Chưa xác nhận đã đóng phiên (không nhận được phản hồi). Không cần thu tiền lại. Kiểm tra bàn rồi bấm lại nếu phiên còn mở: đóng lại là an toàn.';
      } catch (_) {
        closeProblem =
            'Chưa xác nhận đã đóng phiên. Không cần thu tiền lại; tải lại bàn rồi kiểm tra.';
      } finally {
        check.dispose();
      }
    }
    repo.dispose();
    if (ok) {
      closeNotice = 'Đã đóng phiên của bàn ${table.code}.';
      closeProblem = null;
      unawaited(load());
    }
    closing = false;
    _notify();
    return ok;
  }

  // ---- Recovery of commands found in the journal ----

  /// What the journal still holds for this person at this branch, and that this run is not already handling on its own screen. Opening
  /// the app only lists them; sending is always the cashier's choice.
  List<PendingCommand> get recoverable {
    final actor = operations.identity.user?.id;
    if (actor == null) return const [];
    return [
      for (final e in journal.forActor(actor, branchId))
        if (!journal.isLive(e)) e,
    ];
  }

  int get otherPending {
    final actor = operations.identity.user?.id;
    return actor == null ? 0 : journal.otherCount(actor, branchId);
  }

  Future<void> recoverCheck(PendingCommand entry) => payments.checkEntry(entry);

  Future<void> recoverResend(PendingCommand entry) async {
    if (entry.kind != PendingKind.order) return payments.resendEntry(entry);
    if (payments.recoveryBusy) return;
    payments.recoveryNotice = null;
    payments.recoveryProblem = null;
    final isTakeaway = entry.body['type'] == 'Takeaway';
    if (!isTakeaway && tables.isEmpty) await loadTables();
    final table = isTakeaway
        ? null
        : tables.where((t) => t.id == entry.subjectId).firstOrNull;
    if (!isTakeaway && table == null) {
      payments.recoveryProblem =
          'Không tìm thấy bàn của đơn này trên sơ đồ. Tải lại sơ đồ bàn rồi thử lại.';
      _notify();
      return;
    }
    final ok = await order.resendRecovered(entry, table);
    payments.recoveryNotice = order.notice;
    payments.recoveryProblem = ok ? null : order.problem ?? order.uncertain;
    _notify();
  }

  Future<void> recoverDiscard(PendingCommand entry) =>
      payments.discardEntry(entry);

  /// Opens what a recovered command is about: the table of an order (so its bill can be read), or the takeaway order.
  void recoverOpenTable(PendingCommand entry) {
    if (entry.kind == PendingKind.takeawayCash ||
        entry.kind == PendingKind.takeawayTransfer) {
      showSection(CashierSection.takeaway);
      selectWorkOrder(entry.subjectId, takeaway: true);
      return;
    }
    if (entry.body['type'] == 'Takeaway') {
      showSection(CashierSection.takeaway);
      return;
    }
    showSection(CashierSection.tables);
    selectTable(entry.subjectId);
  }

  @override
  void dispose() {
    _disposed = true;
    journal.removeListener(_notify);
    dashboard.removeListener(_notify);
    dashboard.dispose();
    order.removeListener(_notify);
    order.dispose();
    takeaway.removeListener(_notify);
    takeaway.dispose();
    history.removeListener(_notify);
    history.dispose();
    board.removeListener(_notify);
    board.dispose();
    board.source.dispose();
    shifts.removeListener(_notify);
    shifts.dispose();
    schedule.removeListener(_notify);
    schedule.dispose();
    payslips.removeListener(_notify);
    payslips.dispose();
    owners.removeListener(_notify);
    owners.dispose();
    reports.removeListener(_notify);
    reports.dispose();
    notifications.removeListener(_notify);
    notifications.dispose();
    payments.removeListener(_notify);
    payments.dispose();
    transfer.removeListener(_notify);
    transfer.dispose();
    super.dispose();
  }
}
