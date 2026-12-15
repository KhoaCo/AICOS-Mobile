import 'package:flutter/foundation.dart';
import '../models/authentication_models.dart';
import '../models/cashier_dashboard_data.dart';
import '../models/main_operations.dart';
import '../repositories/main_cashier_dashboard_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/display_formatters.dart';

class CashierDashboardController extends ChangeNotifier {
  CashierDashboardController(this.repository, {this.onExpired});
  final MainCashierDashboardRepository repository;
  final VoidCallback? onExpired;
  CashierPeriod period = CashierPeriod.today();
  CashierCollections? collections;
  List<JsonObject> shifts = [], transfers = [];
  List<CashierPendingBill> bills = [];
  List<MainTableSession> _sessions = [];
  String? shiftError, collectionsError, billsError, capabilitiesError;
  bool busy = false, loadingMore = false, transferEnabled = false;
  int _generation = 0, _checked = 0;
  bool _disposed = false;
  bool _expiredNotified = false;
  int get checkedSessions => _checked;
  bool get hasMore => _checked < _sessions.length;
  JsonObject? get currentShift => shifts
      .where((s) => s['cashierId'] == repository.actor && s['status'] == 'OPEN')
      .firstOrNull;
  JsonObject? get lastClosed => shifts
      .where(
        (s) => s['cashierId'] == repository.actor && s['status'] == 'CLOSED',
      )
      .firstOrNull;
  List<CashierActivity> get activities {
    final result = <CashierActivity>[
      for (final row in collections?.rows ?? <JsonObject>[])
        CashierActivity(
          'payment:${row['eventId']}',
          row['method'] == 'Cash'
              ? 'Thanh toán tiền mặt'
              : row['method'] == 'Mock'
              ? 'QR thử nghiệm đã xác nhận'
              : row['method'] == 'PayOS'
              ? 'Thanh toán QR payOS'
              : 'Khoản thu ${row['method']}',
          '${formatVnd(wholeVnd(row['amount']))} · ${row['reference']}',
          DateTime.parse(row['paidAtUtc'] as String),
          financial: true,
        ),
      for (final row in transfers)
        if (period.contains(DateTime.parse(row['createdAtUtc'] as String)))
          CashierActivity(
            'transfer:${row['id']}',
            'Chuyển bàn ${row['sourceCode']} → ${row['tableCode']}',
            row['syncStatus'] == 'COMPLETED'
                ? 'Đã đồng bộ · Không phải khoản thu'
                : 'Đang chờ đồng bộ',
            DateTime.parse(row['createdAtUtc'] as String),
          ),
      for (final row in shifts)
        if (row['closedAtUtc'] != null &&
            period.contains(DateTime.parse(row['closedAtUtc'] as String)))
          CashierActivity(
            'shift:${row['id']}',
            'Kết ca ${row['code']}',
            'Lịch sử ca · Không cộng thêm vào tổng thu',
            DateTime.parse(row['closedAtUtc'] as String),
          ),
    ];
    result.sort((a, b) => b.time.compareTo(a.time));
    return result;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String _error(Object e) {
    if (e is SessionExpiredException) {
      if (!_expiredNotified) {
        _expiredNotified = true;
        onExpired?.call();
      }
      return 'Phiên đăng nhập đã hết hạn.';
    }
    return e is MainBackendException && {404, 503}.contains(e.statusCode)
        ? 'Hệ thống chưa cung cấp hoặc chưa bật tính năng này.'
        : e is MainBackendException && e.statusCode == 403
        ? 'Tài khoản không đủ quyền xem dữ liệu này.'
        : e is MainBackendException
        ? e.message
        // A refusal the app raised itself (the account may not read this branch's money) carries its own reason.
        : e is AuthenticationException
        ? e.message
        : 'Chưa tải được dữ liệu đã xác minh. Kiểm tra kết nối và thử lại.';
  }

  Future<void> load({CashierPeriod? range}) async {
    if (_disposed) return;
    final generation = ++_generation;
    final actor = repository.actor;
    if (range != null) period = range;
    busy = true;
    loadingMore = false;
    collections = null;
    shifts = [];
    transfers = [];
    bills = [];
    _sessions = [];
    _checked = 0;
    shiftError = collectionsError = billsError = capabilitiesError = null;
    transferEnabled = false;
    _notify();
    bool active() =>
        !_disposed &&
        generation == _generation &&
        repository.operations.identity.user?.id == actor;
    Future<void> read(
      Future<void> Function() work,
      void Function(String) failure,
    ) async {
      try {
        repository.authorize();
        await work();
      } catch (e) {
        if (active()) failure(_error(e));
      }
    }

    await Future.wait([
      read(() async {
        final value = await repository.readShifts();
        if (active()) shifts = value;
      }, (e) => shiftError = e),
      read(() async {
        final value = await repository.collections(period);
        if (active()) collections = value;
      }, (e) => collectionsError = e),
      read(() async {
        final value = await repository.sessions();
        if (active()) {
          _sessions = value;
          await _page(generation);
        }
      }, (e) => billsError = e),
      read(() async {
        final caps = await repository.capabilities();
        if (!active()) return;
        transferEnabled = caps['durableTableTransfer'] == true;
        if (transferEnabled) {
          final rows = await repository.transfers();
          if (active()) transfers = rows;
        }
      }, (e) => capabilitiesError = e),
    ]);
    if (active()) {
      busy = false;
      _notify();
    }
  }

  Future<void> _page(int generation) async {
    final page = _sessions.skip(_checked).take(6).toList();
    // Sequential bounded reads avoid a burst of one HTTP request per active table.
    for (final session in page) {
      if (_disposed || generation != _generation) return;
      try {
        final bill = await repository.bill(session);
        if (_disposed || generation != _generation) return;
        if (bill != null) bills.add(bill);
        _checked++;
      } on SessionExpiredException {
        rethrow;
      } catch (e) {
        if (_disposed || generation != _generation) return;
        if (e is MainBackendException && e.errorCode == 'billing.empty') {
          _checked++;
          continue;
        }
        billsError =
            e is MainBackendException && e.errorCode == 'billing.legacy_payment'
            ? 'Bàn ${session.tableCode}: ${_error(e)}'
            : _error(e);
        if (e is MainBackendException && {404, 503}.contains(e.statusCode)) {
          break;
        }
        _checked++;
      }
    }
  }

  Future<void> more() async {
    if (busy || loadingMore || !hasMore) return;
    loadingMore = true;
    billsError = null;
    _notify();
    final generation = _generation;
    try {
      await _page(generation);
    } catch (e) {
      if (generation == _generation) billsError = _error(e);
    }
    if (generation == _generation) {
      loadingMore = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}
