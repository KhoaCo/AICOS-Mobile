import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_repository.dart';

enum LoadStatus { idle, loading, ready, error }

sealed class ScanOutcome {
  const ScanOutcome();
}

class ScanAccepted extends ScanOutcome {
  const ScanAccepted(this.session);
  final TableSession session;
}

class ScanFailed extends ScanOutcome {
  const ScanFailed(this.message);
  final String message;
}

/// A valid QR for another table/branch while nothing is in progress: the guest must confirm the switch.
class ScanNeedsConfirm extends ScanOutcome {
  const ScanNeedsConfirm(
    this.session,
    this.branch, {
    required this.otherBranch,
  });
  final TableSession session;
  final CustomerBranch branch;
  final bool otherBranch;
}

/// A valid QR for another table/branch while a cart, order or payment is in progress: refused, nothing is cleared.
class ScanBlocked extends ScanOutcome {
  const ScanBlocked(this.message);
  final String message;
}

/// Identity + branch + table session. Knows nothing about Staff auth; login never touches cart, session or keys.
class CustomerContextController extends ChangeNotifier {
  CustomerContextController(
    this._repository, {
    this.capabilitiesRetryDelays = const [
      Duration(seconds: 2),
      Duration(seconds: 5),
      Duration(seconds: 10),
      Duration(seconds: 20),
      Duration(seconds: 30),
    ],
  });
  final CustomerRepository _repository;

  /// When the server could not be asked about its capabilities (the network was not ready yet), each entry is one more try, in order. When
  /// they run out the app waits for the next return to the foreground or reload instead of staying silent for the whole session.
  final List<Duration> capabilitiesRetryDelays;
  Timer? _capabilitiesRetry;
  var _capabilitiesTry = 0;

  /// Called when the capabilities became known after the first attempt failed, so what depends on them can load.
  void Function()? onCapabilitiesLearned;

  /// Provided by the order controller: true when a cart, order or payment attempt exists.
  bool Function() hasActivity = () => false;

  List<CustomerBranch> branches = const [];
  CustomerBranch? branch;
  TableSession? session;
  CustomerIdentity? identity;
  LoadStatus status = LoadStatus.idle;
  String? error;
  bool scanning = false;
  final _seenEvents = <String>{};

  bool get isCustomer => identity != null;

  /// Session must come from a valid QR, belong to the selected branch, be OPEN and not lock checkout.
  bool get canOrder {
    final s = session;
    return s != null && s.acceptsOrders && s.branchId == branch?.id;
  }

  Future<void> load() async {
    status = LoadStatus.loading;
    error = null;
    notifyListeners();
    // Ordering at the table is only offered when the server says it can do it (never throws; Demo has nothing to ask).
    await _repository.refreshCapabilities();
    _capabilitiesTry = 0;
    _watchCapabilities();
    try {
      branches = await _repository.branches();
      branch ??= branches.isEmpty ? null : branches.first;
      status = LoadStatus.ready;
    } on CustomerApiException catch (e) {
      status = LoadStatus.error;
      error = e.message;
    }
    notifyListeners();
  }

  /// Why the branch cannot change right now, or null when it can.
  String? branchChangeBlockedReason() => hasActivity()
      ? 'Bạn đang có giỏ hàng hoặc đơn ở bàn ${session?.tableCode ?? ''}. Hoàn tất hoặc nhờ nhân viên hỗ trợ trước khi đổi chi nhánh.'
      : null;

  /// Switching branch leaves any table session that has no activity.
  bool selectBranch(CustomerBranch next) {
    if (next.id == branch?.id) return true;
    if (branchChangeBlockedReason() != null) return false;
    branch = next;
    session = null;
    _repository.watchSession(null);
    notifyListeners();
    return true;
  }

  Future<ScanOutcome> scan(String code) async {
    if (scanning) return const ScanBlocked('Đang kiểm tra mã QR…');
    scanning = true;
    notifyListeners();
    try {
      final result = await _repository.resolveQr(code);
      switch (result) {
        case QrScanFailed():
          return ScanFailed(result.message);
        case QrScanOk():
          final current = session;
          if (current?.id == result.session.id) {
            session = result.session;
            return ScanAccepted(result.session);
          }
          final otherBranch = result.branch.id != branch?.id;
          if (current == null && !otherBranch) {
            return _adopt(result.session, result.branch);
          }
          if (hasActivity()) {
            return ScanBlocked(
              'Bạn đang có giỏ hàng hoặc đơn ở bàn ${current?.tableCode ?? ''}. '
              'Không thể đổi bàn tại đây; hãy nhờ nhân viên hỗ trợ.',
            );
          }
          return ScanNeedsConfirm(
            result.session,
            result.branch,
            otherBranch: otherBranch,
          );
      }
    } on CustomerApiException catch (e) {
      // A failed scan never destroys the context that is already valid.
      return ScanFailed(e.message);
    } finally {
      scanning = false;
      notifyListeners();
    }
  }

  ScanOutcome confirmScan(ScanNeedsConfirm pending) => hasActivity()
      ? const ScanBlocked('Đang có giỏ hàng hoặc đơn, không thể đổi bàn.')
      : _adopt(pending.session, pending.branch);

  ScanOutcome _adopt(TableSession next, CustomerBranch nextBranch) {
    session = next;
    branch = nextBranch;
    _repository.watchSession(next.id);
    notifyListeners();
    return ScanAccepted(next);
  }

  /// Leaves the table context; refused while anything is in progress.
  bool leaveTable() {
    if (hasActivity()) return false;
    session = null;
    _repository.watchSession(null);
    notifyListeners();
    return true;
  }

  Future<void> login(String email, String password) async {
    identity = await _repository.login(email, password);
    notifyListeners();
  }

  /// Personal data is dropped at once and the server session is ended in the background; the public table context (table, cart, orders of
  /// the table) is untouched.
  void logout() {
    identity = null;
    notifyListeners();
    unawaited(_repository.logout());
  }

  var _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _capabilitiesRetry?.cancel();
    super.dispose();
  }

  /// Schedules the next try while the server's capabilities are still unknown; does nothing once they are known or the tries ran out.
  void _watchCapabilities() {
    _capabilitiesRetry?.cancel();
    _capabilitiesRetry = null;
    if (_disposed || _repository.capabilitiesKnown) return;
    if (_capabilitiesTry >= capabilitiesRetryDelays.length) return;
    _capabilitiesRetry = Timer(capabilitiesRetryDelays[_capabilitiesTry++], () {
      unawaited(_askCapabilitiesAgain());
    });
  }

  Future<void> _askCapabilitiesAgain() async {
    await _repository.refreshCapabilities();
    if (_disposed) return;
    if (_repository.capabilitiesKnown) {
      _capabilitiesRetry?.cancel();
      _capabilitiesRetry = null;
      _capabilitiesTry = 0;
      notifyListeners();
      onCapabilitiesLearned?.call();
    } else {
      _watchCapabilities();
    }
  }

  /// The app came back to the foreground and the server has still never answered: ask right now instead of waiting for the timer.
  Future<void> recheckCapabilities() async {
    if (_disposed || _repository.capabilitiesKnown) return;
    _capabilitiesRetry?.cancel();
    _capabilitiesRetry = null;
    await _askCapabilitiesAgain();
  }

  /// Reads tier and points again: when the first sign-in could not get them, or ([force]) because they may have changed (a payment of the
  /// member's order earns points a moment later). Nothing changes when the server does not answer.
  Future<void> refreshIdentity({bool force = false}) async {
    final current = identity;
    if (current == null || (!force && current.detailsKnown)) return;
    try {
      final fresh = await _repository.refreshIdentity(current);
      if (!_disposed && identity?.id == current.id && fresh.detailsKnown) {
        identity = fresh;
        notifyListeners();
      }
    } on CustomerApiException {
      // Signed out meanwhile (the expiry event handles it) or still no answer: keep what is shown.
    }
  }

  /// Saves the profile on the server (Demo: in the app) and shows what the server now holds. A refusal leaves the old profile and throws a
  /// [CustomerApiException] for the screen to show.
  Future<void> updateProfile({
    String? name,
    String? phone,
    DateTime? birthday,
  }) async {
    final current = identity;
    if (current == null) return;
    final saved = await _repository.updateProfile(
      current,
      name: name,
      phone: phone,
      birthday: birthday,
    );
    // Signed out or switched account while saving: drop the answer.
    if (identity?.id != current.id) return;
    identity = saved;
    notifyListeners();
  }

  /// Applies a session event; repeats and stale (backwards) states are ignored.
  void onEvent(CustomerEvent event) {
    if (event is AccountExpiredEvent && _seenEvents.add(event.id)) {
      // The server refused the member's session: personal data goes, the table and cart stay.
      if (identity != null) {
        identity = null;
        notifyListeners();
      }
      return;
    }
    if (event is! SessionChangedEvent || !_seenEvents.add(event.id)) return;
    final current = session;
    if (current == null || current.id != event.session.id) return;
    if (event.session.status.index < current.status.index) return;
    session = event.session;
    notifyListeners();
  }

  Future<void> refreshSession() async {
    final current = session;
    if (current == null) return;
    try {
      final fresh = await _repository.refreshSession(current.id);
      if (fresh.status.index >= current.status.index) {
        session = fresh;
        notifyListeners();
      }
    } on CustomerApiException {
      // Keep the last known context; the screen shows its own retry.
    }
  }
}
