import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../models/customer/customer_models.dart';
import '../../repositories/customer/customer_repository.dart';
import '../../repositories/customer/main_customer_repository.dart';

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
    this.brand,
  });
  final TableSession session;
  final CustomerBranch branch;
  final bool otherBranch;

  /// Set when the table belongs to another brand than the one in use: accepting it switches the brand too.
  final CustomerBrand? brand;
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

  /// Every public brand (Main API only; Demo has one brand and leaves this empty) and the one in use.
  List<CustomerBrand> brands = const [];
  CustomerBrand? brand;

  /// True while the brand is being switched (its branches and, for a member, the member profile at that brand are read).
  bool switchingBrand = false;

  MainCustomerRepository? get _main {
    final repository = _repository;
    return repository is MainCustomerRepository ? repository : null;
  }

  /// Brand-aware features (brand list, sign-up) exist only against the real Backend.
  bool get multiBrand => _main != null;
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
      final main = _main;
      if (main != null) {
        try {
          brands = await main.brands();
          brand = main.currentBrand;
        } on CustomerApiException {
          // The branches of the build brand already loaded: the brand list only adds the choice of another brand.
        }
      }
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

  /// Why the brand cannot change right now, or null when it can (same rule as changing branch).
  String? brandChangeBlockedReason() => branchChangeBlockedReason();

  /// Uses [next] from now on: its branches (the first is selected until the guest picks one), its menu and, for a signed-in member, the
  /// member profile at that brand. Refused (false) while a cart, order or payment is in progress. Throws [CustomerApiException] when the
  /// server refuses.
  Future<bool> selectBrand(CustomerBrand next) async {
    final main = _main;
    if (main == null) return false;
    if (next.code == brand?.code && branches.isNotEmpty) return true;
    if (brandChangeBlockedReason() != null) return false;
    switchingBrand = true;
    notifyListeners();
    try {
      final member = await main.useBrand(next.code);
      final list = await main.branches();
      brand = next;
      branches = list;
      branch = list.isEmpty ? null : list.first;
      session = null;
      _repository.watchSession(null);
      if (member != null && identity != null) identity = member;
      return true;
    } finally {
      switchingBrand = false;
      notifyListeners();
    }
  }

  /// Step 1 of the sign-up (Main API): the account is created pending and a code is mailed; nobody is signed in yet.
  Future<SignUpPending> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    final main = _main;
    if (main == null) {
      throw const CustomerApiException(
        'Đăng ký chỉ dùng được khi kết nối Backend thật.',
      );
    }
    return main.register(fullName: fullName, email: email, password: password);
  }

  Future<void> requestPasswordReset(String email) {
    final main = _main;
    if (main == null) {
      throw const CustomerApiException(
        'Khôi phục mật khẩu chỉ dùng được khi kết nối Backend thật.',
      );
    }
    return main.requestPasswordReset(email);
  }

  Future<void> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) {
    final main = _main;
    if (main == null) {
      throw const CustomerApiException(
        'Khôi phục mật khẩu chỉ dùng được khi kết nối Backend thật.',
      );
    }
    return main.resetPassword(
      email: email,
      code: code,
      newPassword: newPassword,
    );
  }

  Future<SignUpPending> resendRegistration(String email) {
    final main = _main;
    if (main == null) {
      throw const CustomerApiException(
        'Đăng ký chỉ dùng được khi kết nối Backend thật.',
      );
    }
    return main.resendRegistration(email);
  }

  /// Step 2: the emailed code activates the account and signs the new member in at the brand in use.
  Future<void> verifyRegistration(String email, String code) async {
    final main = _main;
    if (main == null) {
      throw const CustomerApiException(
        'Đăng ký chỉ dùng được khi kết nối Backend thật.',
      );
    }
    final wasGuest = identity == null;
    identity = await main.verifyRegistration(email, code);
    // The new member is not the guest who scanned the table: the guest's table stays with the guest and the cashier.
    if (wasGuest && session != null) {
      session = null;
      _repository.watchSession(null);
    }
    notifyListeners();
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
          final inUse = _main?.tenantCode ?? brand?.code;
          final otherBrand =
              result.brand != null && result.brand!.code != inUse;
          final otherBranch = otherBrand || result.branch.id != branch?.id;
          // A new sitting at the same table, or any table once the old one is paid or closed, needs no "change table" question.
          final sameTable =
              current != null &&
              current.branchId == result.session.branchId &&
              current.tableCode == result.session.tableCode;
          final finished =
              current != null && current.status != TableSessionStatus.open;
          if ((current == null ||
                  ((sameTable || finished) && !hasActivity())) &&
              !otherBranch) {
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
            brand: otherBrand ? result.brand : null,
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
      : _adopt(pending.session, pending.branch, brand: pending.brand);

  ScanOutcome _adopt(
    TableSession next,
    CustomerBranch nextBranch, {
    CustomerBrand? brand,
  }) {
    session = next;
    branch = nextBranch;
    if (brand != null) unawaited(_enterBrandOf(brand, nextBranch));
    _repository.watchSession(next.id);
    notifyListeners();
    return ScanAccepted(next);
  }

  /// The accepted table belongs to [next]: the app now works with that brand (its branch list, the member profile there). The table session
  /// is already open and works with its own token, so ordering never waits for this.
  Future<void> _enterBrandOf(
    CustomerBrand next,
    CustomerBranch tableBranch,
  ) async {
    final main = _main;
    if (main == null) return;
    try {
      // The brand is set only once the member token is for it, so personal data is never read at the old brand under the new name.
      final member = await main.useBrand(next.code);
      final list = await main.branches();
      if (_disposed) return;
      branches = list.any((b) => b.id == tableBranch.id)
          ? list
          : [tableBranch, ...list];
      if (member != null && identity != null) identity = member;
    } on CustomerApiException {
      // The table still works; only the member profile at the new brand could not be read (the account screen reads it again).
    }
    if (_disposed) return;
    brand = next;
    notifyListeners();
  }

  /// The table is paid and served (or closed by staff): the phone is done with it. Unlike [leaveTable] it is not refused by orders, which
  /// are all settled by then.
  void leavePaidTable() {
    if (session == null) return;
    session = null;
    _repository.watchSession(null);
    notifyListeners();
  }

  /// Leaves the table context; refused while anything is in progress.
  bool leaveTable() {
    if (hasActivity()) return false;
    session = null;
    _repository.watchSession(null);
    notifyListeners();
    return true;
  }

  Future<void> login(String email, String password) =>
      _enter(() => _repository.login(email, password));

  /// Phone sign-in is offered only against the real Backend (the number is checked there with the Firebase token).
  bool get phoneLogin => _main != null;

  /// Signs in with the Firebase ID token obtained from the SMS code; a new number gets an account named [fullName].
  Future<void> loginWithPhone(String idToken, {String? fullName}) {
    final main = _main;
    if (main == null) {
      throw const CustomerApiException(
        'Đăng nhập bằng số điện thoại chỉ dùng được khi kết nối Backend thật.',
      );
    }
    return _enter(() => main.loginWithPhone(idToken, fullName: fullName));
  }

  /// Signs in with the ID token Google gave for the customer's Google account; a new account is created at once.
  Future<void> loginWithGoogle(String idToken) {
    final main = _main;
    if (main == null) {
      throw const CustomerApiException(
        'Đăng nhập bằng Google chỉ dùng được khi kết nối Backend thật.',
      );
    }
    return _enter(() => main.loginWithGoogle(idToken));
  }

  Future<void> _enter(Future<CustomerIdentity> Function() signIn) async {
    final wasGuest = identity == null;
    identity = await signIn();
    // A guest and a member are two different people: the table the guest scanned (with its cart and orders) stays with the guest and the
    // cashier, and the member starts without a table.
    if (wasGuest && session != null) {
      session = null;
      _repository.watchSession(null);
    }
    // The table this member left when signing out comes back, with its orders, if they sign in again on this phone at the same branch.
    final parked = _parked;
    if (parked != null &&
        _parkedFor == identity?.id &&
        session == null &&
        parked.branchId == branch?.id) {
      session = parked;
      _repository.watchSession(parked.id);
    }
    _parked = null;
    _parkedFor = null;
    notifyListeners();
  }

  /// The table a member was at when they signed out, kept in memory only for that member.
  TableSession? _parked;
  String? _parkedFor;

  /// Signing out makes the phone a guest again: personal data and the member's table (its cart and orders) leave the phone, so another
  /// table can be scanned. The orders stay at the shop; the same member gets the table back by signing in again. The server session is
  /// ended in the background.
  void logout() {
    final member = identity?.id;
    if (member != null && session != null) {
      _parked = session;
      _parkedFor = member;
    }
    identity = null;
    if (member != null && session != null) {
      session = null;
      _repository.watchSession(null);
    }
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
