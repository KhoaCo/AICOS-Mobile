import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_cash_payment.dart';
import '../models/main_operations.dart';
import '../models/session_backend_bill.dart';
import '../repositories/main_cash_payment_repository.dart';
import '../repositories/main_cash_precheck_repository.dart';
import '../repositories/main_cashier_shift_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../services/main_backend_client.dart';
import '../utils/display_formatters.dart';
import '../utils/vietqr_payload.dart';
import 'recovery_journal.dart';

/// Money commands of the Cashier workspace on the real Backend: cash collection on a table's bill and the cashier shift (open, close).
///
/// Every command is **written to the recovery journal before it is sent** and removed only when the Backend gave a definite answer. A
/// command without an answer therefore survives a lost connection, a crash and a restart: nothing else of that kind can be started for the
/// same subject, and the only ways forward are to send the very same request again (same key, same body), to read the bill/shift and let
/// the Backend say what happened, or — after the cashier has checked — to drop it. Opening the app never sends anything by itself.
/// If the journal cannot be written, the command is not sent.
///
/// The bill is read again right before cash is recorded, and nothing is sent if the total the cashier confirmed is no longer the bill's
/// total. The Backend revalidates everything (shift, total, fingerprint, drawer). The whole feature is off unless [enabled]
/// (build flag `AICOS_DESKTOP_PAYMENTS`).
class DesktopPaymentController extends ChangeNotifier {
  /// What a transfer refused with `dependency_unavailable` means: the branch has no verified transfer channel, nothing was recorded.
  static const channelOffText =
      'Chi nhánh chưa bật kênh này (chuyển khoản hoặc QR payOS cần cấu hình thanh toán). Dùng tiền mặt hoặc báo quản lý.';

  DesktopPaymentController({
    required this.operations,
    required this.branchId,
    required this.shifts,
    required this.journal,
    required this.enabled,
    this.onExpired,
    this.onChanged,
  }) {
    journal.addListener(_notify);
  }

  final MainOperationsRepository operations;
  final String branchId;

  /// Read-only use: the cashier's shifts, to check a pending open/close.
  final MainCashierShiftRepository shifts;
  final RecoveryJournal journal;
  final bool enabled;
  final VoidCallback? onExpired;

  /// Money was recorded (or a pending command was settled): the bill, tables and dashboard are read again.
  final VoidCallback? onChanged;

  bool _disposed = false;
  final Set<String> _stale = {};

  /// What the last bill command did, for the banner of that table.
  String? billNotice;
  String? billProblem;
  String? billSessionId;
  bool billBusy = false;

  String? shiftNotice;
  String? shiftProblem;
  bool shiftBusy = false;

  /// Result of the last action on a recovered entry (check / resend / drop).
  String? recoveryNotice;
  String? recoveryProblem;
  bool recoveryBusy = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  String? get _actorId => operations.identity.user?.id;

  Iterable<PendingCommand> get _mine {
    final id = _actorId;
    return id == null ? const [] : journal.forActor(id, branchId);
  }

  PendingCommand? _entry(PendingKind kind, [String? subject]) => _mine
      .where(
        (e) => e.kind == kind && (subject == null || e.subjectId == subject),
      )
      .firstOrNull;

  /// A cash / transfer / QR command for this session was sent (or is about to be) and nothing definite came back.
  bool uncertainFor(String sessionId) => billEntry(sessionId) != null;

  /// The bill was read after a restart and is no longer the bill this request was made for: the old request cannot be resent.
  bool isStale(PendingCommand c) => _stale.contains(c.id);

  bool get shiftUncertain =>
      _entry(PendingKind.shiftOpen) != null ||
      _entry(PendingKind.shiftClose) != null;

  PendingCommand? get shiftEntry =>
      _entry(PendingKind.shiftOpen) ?? _entry(PendingKind.shiftClose);

  bool get anyBusy => billBusy || shiftBusy || recoveryBusy || takeawayBusy;

  void dismissBill() {
    billNotice = null;
    billProblem = null;
    _notify();
  }

  void dismissShift() {
    shiftNotice = null;
    shiftProblem = null;
    _notify();
  }

  void dismissRecovery() {
    recoveryNotice = null;
    recoveryProblem = null;
    _notify();
  }

  String _text(Object e, String fallback) =>
      e is AuthenticationException ? e.message : fallback;

  static String _newKey() => List.generate(
    24,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  /// A fresh read of whether cash may be taken now. The command still revalidates on the server.
  Future<CashPrecheckResult?> precheck() async {
    billProblem = null;
    try {
      return await MainCashPrecheckRepository(operations, branchId).check();
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      billProblem = _text(
        e,
        'Chưa kiểm tra được điều kiện thu tiền mặt. Kiểm tra kết nối rồi thử lại.',
      );
      _notify();
    }
    return null;
  }

  Future<SessionBackendBill> _readBill(String sessionId) async {
    final bill = SessionBackendBill.fromJson(
      jsonObject(
        await operations.identity.request(
          'GET',
          '/api/v1/payments/bills?sessionId=${Uri.encodeQueryComponent(sessionId)}',
        ),
      ),
    );
    if (bill.sessionId != sessionId || bill.branchId != branchId) {
      throw const FormatException('Bill không khớp phiên đang xem.');
    }
    return bill;
  }

  // ---- Commands on a bill: cash, bank transfer, QR ----

  static const _billKinds = {
    PendingKind.cash,
    PendingKind.transfer,
    PendingKind.qrCreate,
  };

  /// The unanswered cash / transfer / QR command of a table session, if any. Only one can exist per session.
  PendingCommand? billEntry(String sessionId) => _mine
      .where((c) => _billKinds.contains(c.kind) && c.subjectId == sessionId)
      .firstOrNull;

  /// Records cash for the bill the cashier confirmed. Returns true only when the Backend answered that the bill is paid.
  Future<bool> collectCash({
    required MainTableSession session,
    required SessionBackendBill shown,
    required int tendered,
  }) => _billCommand(
    session: session,
    shown: shown,
    kind: PendingKind.cash,
    path: 'cash',
    label: 'Thu tiền mặt bàn ${session.tableCode}, ${formatVnd(shown.total)}',
    body: (fresh) => {
      'sessionId': session.id,
      'fingerprint': fresh.fingerprint,
      'amountTendered': tendered,
      'confirmReceived': true,
    },
  );

  /// Records a bank transfer the cashier saw arrive in the bank app. Same safeguards as cash; no drawer, so no shift check.
  Future<bool> confirmTransfer({
    required MainTableSession session,
    required SessionBackendBill shown,
    required int received,
  }) => _billCommand(
    session: session,
    shown: shown,
    kind: PendingKind.transfer,
    path: 'transfer',
    label:
        'Xác nhận chuyển khoản bàn ${session.tableCode}, ${formatVnd(shown.total)}',
    body: (fresh) => {
      'sessionId': session.id,
      'fingerprint': fresh.fingerprint,
      'amountTendered': received,
      'confirmReceived': true,
    },
  );

  /// Asks the Backend for a payOS QR for the bill. Returns true when the Backend answered that a QR is waiting for the customer.
  Future<bool> createQr({
    required MainTableSession session,
    required SessionBackendBill shown,
  }) => _billCommand(
    session: session,
    shown: shown,
    kind: PendingKind.qrCreate,
    path: 'qr',
    label:
        'Tạo QR thanh toán bàn ${session.tableCode}, ${formatVnd(shown.total)}',
    needsQr: true,
    body: (fresh) => {
      'sessionId': session.id,
      'fingerprint': fresh.fingerprint,
      'providerCode': fresh.effectiveQrProvider,
    },
  );

  Future<bool> _billCommand({
    required MainTableSession session,
    required SessionBackendBill shown,
    required PendingKind kind,
    required String path,
    required String label,
    required Map<String, dynamic> Function(SessionBackendBill fresh) body,
    bool needsQr = false,
  }) async {
    final actor = _actorId;
    if (!enabled || billBusy || actor == null) return false;
    billSessionId = session.id;
    if (billEntry(session.id) != null) {
      billProblem =
          'Đang chờ xác minh một yêu cầu thanh toán trước của bàn này. Gửi lại đúng yêu cầu cũ hoặc kiểm tra bill; không tạo thêm.';
      _notify();
      return false;
    }
    billBusy = true;
    billNotice = null;
    billProblem = null;
    _notify();
    try {
      // The cashier confirmed against the bill on screen; take the bill as it is now and compare.
      final fresh = await _readBill(session.id);
      if (fresh.fingerprint != shown.fingerprint ||
          fresh.total != shown.total) {
        billProblem =
            'Bill của bàn vừa thay đổi (có thể có món mới). Chưa thực hiện; xem lại số tiền rồi làm lại.';
        onChanged?.call();
        return false;
      }
      if (!fresh.canCollect || (needsQr && !fresh.qrAvailable)) {
        billProblem = 'Bill này không còn thực hiện được. Tải lại bill.';
        onChanged?.call();
        return false;
      }
      final command = PendingCommand(
        kind: kind,
        actorId: actor,
        branchId: branchId,
        subjectId: session.id,
        fingerprint: fresh.fingerprint,
        label: label,
        path: '/api/v1/payments/bills/${fresh.id}/payments/$path',
        key: _newKey(),
        body: body(fresh),
      );
      // Write-ahead: if this cannot be stored, nothing is sent.
      await journal.add(command);
      return await _sendBill(command);
    } on JournalWriteException catch (e) {
      billProblem = e.toString();
      return false;
    } on SessionExpiredException {
      onExpired?.call();
      return false;
    } catch (e) {
      billProblem = _text(
        e,
        'Chưa xác minh được bill. Tải lại trước khi thực hiện.',
      );
      return false;
    } finally {
      billBusy = false;
      _notify();
    }
  }

  /// Sends a bill command exactly as journaled. The entry is removed only on a definite answer.
  Future<bool> _sendBill(PendingCommand c) async {
    if (_actorId != c.actorId) {
      billProblem =
          'Cần đăng nhập đúng nhân viên đã gửi yêu cầu này để kiểm tra lại.';
      return false;
    }
    try {
      final bill = _parseBill(
        await operations.identity.request(
          'POST',
          c.path,
          body: c.body,
          headers: {'Idempotency-Key': c.key},
        ),
        c.subjectId,
      );
      await journal.remove(c.id);
      final ok = c.kind == PendingKind.qrCreate ? bill.pending : bill.paid;
      if (ok) {
        billNotice = switch (c.kind) {
          PendingKind.qrCreate =>
            'Hệ thống đã tạo QR. Chờ khách quét; chỉ hệ thống xác nhận tiền đã nhận.',
          PendingKind.transfer =>
            'Hệ thống đã ghi nhận chuyển khoản ${formatVnd(bill.total)}.',
          _ =>
            'Hệ thống đã ghi nhận thu tiền mặt ${formatVnd(bill.total)}${_changeText(bill)}.',
        };
      } else {
        billProblem =
            'Hệ thống chưa xác nhận kết quả. Kiểm tra bill trước khi làm lại.';
      }
      onChanged?.call();
      return ok;
    } on SessionExpiredException {
      // The sign-in ended: whether it was recorded is unknown, so the entry stays.
      onExpired?.call();
      return false;
    } on MainBackendException catch (e) {
      // A transfer is refused before anything is written when the branch has no verified transfer channel: a definite "not recorded".
      if ({400, 403, 409, 422}.contains(e.statusCode) ||
          (c.kind == PendingKind.transfer &&
              e.errorCode == 'dependency_unavailable')) {
        await journal.remove(c.id);
        billProblem = e.errorCode == 'dependency_unavailable'
            ? channelOffText
            : e.statusCode == 409 &&
                  e.message == MainBackendClient.genericRefusal
            ? 'Bill đã thay đổi hoặc đã có giao dịch khác nên hệ thống từ chối. Đã tải lại; kiểm tra bill.'
            : e.message;
        onChanged?.call();
      }
      return false;
    } catch (_) {
      // No answer (network, timeout, 5xx, unreadable answer): it may have been recorded. The entry stays.
      return false;
    }
  }

  static String _changeText(SessionBackendBill bill) {
    final change = bill.payment?.change;
    return change == null || change == 0
        ? ''
        : ', tiền thối ${formatVnd(change)}';
  }

  SessionBackendBill _parseBill(Object? json, String sessionId) {
    final bill = SessionBackendBill.fromJson(jsonObject(json));
    if (bill.sessionId != sessionId || bill.branchId != branchId) {
      throw const FormatException('Bill không khớp phiên.');
    }
    return bill;
  }

  /// Sends the unanswered bill request again with the same key and body.
  Future<void> retryBill(String sessionId) async {
    final entry = billEntry(sessionId);
    if (entry == null || billBusy || isStale(entry)) return;
    billBusy = true;
    billSessionId = sessionId;
    billNotice = null;
    billProblem = null;
    _notify();
    try {
      await _sendBill(entry);
    } finally {
      billBusy = false;
      _notify();
    }
  }

  /// What the bill says about an unanswered request: it took effect (the entry is dropped), it did not, or the bill moved on and the old
  /// request can no longer be used (the entry is marked and can only be dropped).
  Future<String> _settle(PendingCommand entry, SessionBackendBill bill) async {
    if (bill.paid) {
      await journal.remove(entry.id);
      return 'Bill đã được hệ thống ghi nhận thanh toán. Không thu lại.';
    }
    if (entry.kind == PendingKind.qrCreate && bill.pending) {
      await journal.remove(entry.id);
      return 'Bill đã có QR đang chờ. Dùng QR đó, không tạo lại.';
    }
    if (bill.fingerprint != entry.fingerprint) {
      _stale.add(entry.id);
      return 'Bill đã thay đổi so với lúc làm và chưa được trả. Yêu cầu cũ không còn dùng được; bỏ nó rồi làm lại theo bill mới.';
    }
    return 'Hệ thống chưa thấy giao dịch nào trên bill. Có thể gửi lại đúng yêu cầu cũ (không tạo giao dịch trùng).';
  }

  /// Reads the bill and lets the Backend say whether the unanswered request took effect.
  Future<void> checkBill(String sessionId) async {
    final entry = billEntry(sessionId);
    if (entry == null || billBusy) return;
    billBusy = true;
    billSessionId = sessionId;
    billNotice = null;
    billProblem = null;
    _notify();
    try {
      billNotice = await _settle(entry, await _readBill(sessionId));
      onChanged?.call();
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      billProblem = 'Chưa đọc được bill. Kiểm tra kết nối rồi thử lại.';
    } finally {
      billBusy = false;
      _notify();
    }
  }

  // ---- QR attempt on a bill (payOS) ----

  bool _polling = false;

  /// The fixed (no-amount) bank QR of the branch with a transfer content naming the table and bill; null when the channel is not available.
  Future<({String payload, String content})?> transferQr(
    SessionBackendBill bill,
    String tableCode,
  ) async {
    var content =
        'AICOS ${[if (tableCode.trim().isNotEmpty) tableCode.trim(), shortId(bill.id)].join(' ')}'
            .toUpperCase();
    if (content.length > 25) {
      content = 'AICOS ${shortId(bill.id)}'.toUpperCase();
    }
    try {
      final data = jsonObject(
        await operations.identity.request(
          'GET',
          '/api/v1/payments/staff/transfer-qr?branchId=${Uri.encodeQueryComponent(branchId)}&content=${Uri.encodeQueryComponent(content)}',
        ),
      );
      final payload = data['payload'];
      if (data['available'] != true ||
          payload is! String ||
          !isStaticVietQrPayload(payload)) {
        return null;
      }
      return (payload: payload, content: content);
    } on SessionExpiredException {
      onExpired?.call();
      return null;
    } catch (_) {
      return null; // The dialog simply shows no fixed QR.
    }
  }

  /// Quiet check of a pending payOS QR (asks the Backend to ask payOS). Changes nothing unless the Backend says the payment arrived or
  /// the attempt ended; then the bill is read again. Only the Backend's answer ever marks the bill paid.
  Future<void> pollQr(SessionBackendBill bill) async {
    final p = bill.payment;
    if (_polling ||
        billBusy ||
        p == null ||
        p.providerCode != 'PayOS' ||
        p.status != 'PENDING') {
      return;
    }
    _polling = true;
    try {
      final next = _parseBill(
        await operations.identity.request(
          'POST',
          '/api/v1/payments/bills/${bill.id}/payments/${p.id}/query',
        ),
        bill.sessionId,
      );
      if (next.paid || !next.pending) {
        billSessionId = bill.sessionId;
        billNotice = next.paid
            ? 'Hệ thống đã xác nhận khách thanh toán bằng QR.'
            : null;
        _notify();
        onChanged?.call();
      }
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      // Keep waiting; the safety poll and the live connection read the bill too.
    } finally {
      _polling = false;
    }
  }

  /// The cashier asked to reconcile with payOS now.
  Future<void> queryQr(SessionBackendBill bill) async {
    final p = bill.payment;
    if (billBusy || p == null || p.providerCode != 'PayOS') return;
    billBusy = true;
    billSessionId = bill.sessionId;
    billNotice = null;
    billProblem = null;
    _notify();
    try {
      final next = _parseBill(
        await operations.identity.request(
          'POST',
          '/api/v1/payments/bills/${bill.id}/payments/${p.id}/query',
        ),
        bill.sessionId,
      );
      billNotice = next.paid
          ? 'Hệ thống đã xác nhận khách thanh toán bằng QR.'
          : 'payOS chưa ghi nhận thanh toán. Tiếp tục chờ.';
      onChanged?.call();
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      billProblem =
          'Chưa xác minh được kết quả payOS. Không thu lại tiền; tải lại giao dịch cũ.';
    } finally {
      billBusy = false;
      _notify();
    }
  }

  /// Cancels an unpaid payOS QR. The Backend asks payOS first and refuses when money arrived or the cancel is unconfirmed; then the QR stays.
  Future<void> cancelQr(SessionBackendBill bill) async {
    final p = bill.payment;
    if (!enabled ||
        billBusy ||
        p == null ||
        p.providerCode != 'PayOS' ||
        !bill.pending) {
      return;
    }
    billBusy = true;
    billSessionId = bill.sessionId;
    billNotice = null;
    billProblem = null;
    _notify();
    try {
      _parseBill(
        await operations.identity.request(
          'POST',
          '/api/v1/payments/bills/${bill.id}/payments/${p.id}/cancel',
        ),
        bill.sessionId,
      );
      billNotice =
          'Đã hủy QR. Có thể thu tiền mặt, chuyển khoản hoặc tạo QR mới.';
      onChanged?.call();
    } on SessionExpiredException {
      onExpired?.call();
    } on MainBackendException catch (e) {
      billProblem = switch (e.errorCode) {
        'payment.payos_paid' =>
          'payOS ghi nhận đã có tiền cho QR này nên chưa hủy. Kiểm tra lại trạng thái, không thu tiền khác.',
        'payment.payos_cancel_unconfirmed' =>
          'payOS chưa xác nhận hủy QR. QR được giữ nguyên; thử lại sau, không thu tiền khác.',
        _ => 'Chưa hủy được QR. QR được giữ nguyên.',
      };
      onChanged?.call();
    } catch (_) {
      billProblem = 'Chưa hủy được QR. QR được giữ nguyên.';
    } finally {
      billBusy = false;
      _notify();
    }
  }

  // ---- Takeaway orders: settled by order, never by a table Bill ----

  static const _takeawayKinds = {
    PendingKind.takeawayCash,
    PendingKind.takeawayTransfer,
  };

  /// What the last takeaway money command did, for the banner of that order.
  String? takeawayNotice;
  String? takeawayProblem;
  String? takeawayOrderId;
  bool takeawayBusy = false;

  /// The unanswered cash / transfer command of a takeaway order, if any. Only one can exist per order.
  PendingCommand? takeawayEntry(String orderId) => _mine
      .where((c) => _takeawayKinds.contains(c.kind) && c.subjectId == orderId)
      .firstOrNull;

  void dismissTakeaway() {
    takeawayNotice = null;
    takeawayProblem = null;
    _notify();
  }

  /// Records cash (or a confirmed bank transfer) for a takeaway order. The order and its settlement are read again first (the Backend's own
  /// `prepare` checks: counter role, contract, still payable, no pending or recorded payment), and nothing is sent when the amount changed.
  /// Returns true only when the Backend answered with a matching receipt.
  Future<bool> collectTakeaway({
    required MainOrder order,
    required bool transfer,
    required int tendered,
  }) async {
    final actor = _actorId;
    if (!enabled || takeawayBusy || actor == null) return false;
    takeawayOrderId = order.id;
    if (takeawayEntry(order.id) != null) {
      takeawayProblem =
          'Đang chờ xác minh một yêu cầu thanh toán trước của đơn này. Gửi lại đúng yêu cầu cũ hoặc kiểm tra; không tạo thêm.';
      _notify();
      return false;
    }
    takeawayBusy = true;
    takeawayNotice = null;
    takeawayProblem = null;
    _notify();
    try {
      if (!transfer) {
        // Cash goes into the drawer: it needs an open shift. A transfer does not.
        final pre = await MainCashPrecheckRepository(
          operations,
          branchId,
        ).check();
        if (!pre.allowed) {
          takeawayProblem = pre.needsOpenShift
              ? 'Cần mở ca thu ngân ở Trang chủ trước khi nhận tiền mặt.'
              : 'Hệ thống chưa cho thu tiền mặt lúc này (ca không dùng được).';
          return false;
        }
      }
      final fresh = await MainCashPaymentRepository(
        operations,
      ).prepare(order.id, branchId);
      if (fresh.amount != order.amount) {
        takeawayProblem =
            'Số tiền của đơn vừa thay đổi. Chưa thu tiền; xem lại rồi thu lại.';
        onChanged?.call();
        return false;
      }
      if (tendered < fresh.amount || tendered > 100000000) {
        takeawayProblem =
            'Tiền khách đưa phải đủ số tiền cần thu và không quá 100.000.000đ.';
        return false;
      }
      final command = PendingCommand(
        kind: transfer
            ? PendingKind.takeawayTransfer
            : PendingKind.takeawayCash,
        actorId: actor,
        branchId: branchId,
        subjectId: order.id,
        label:
            '${transfer ? 'Xác nhận chuyển khoản' : 'Thu tiền mặt'} đơn ${order.code}, ${formatVnd(fresh.amount)}',
        path: transfer
            ? '/api/v1/payments/transactions/transfer'
            : '/api/v1/payments/transactions/cash',
        key: _newKey(),
        body: {
          'orderId': order.id,
          'branchId': branchId,
          'amount': fresh.amount,
          'amountTendered': tendered,
        },
      );
      // Write-ahead: if this cannot be stored, nothing is sent.
      await journal.add(command);
      return await _sendTakeaway(command);
    } on JournalWriteException catch (e) {
      takeawayProblem = e.toString();
      return false;
    } on SessionExpiredException {
      onExpired?.call();
      return false;
    } catch (e) {
      takeawayProblem = _text(
        e,
        'Chưa xác minh được đơn. Tải lại trước khi thu tiền.',
      );
      return false;
    } finally {
      takeawayBusy = false;
      _notify();
    }
  }

  /// Sends a takeaway money command exactly as journaled. The entry is removed only on a definite answer.
  Future<bool> _sendTakeaway(PendingCommand c) async {
    if (_actorId != c.actorId) {
      takeawayProblem =
          'Cần đăng nhập đúng nhân viên đã gửi yêu cầu này để kiểm tra lại.';
      return false;
    }
    try {
      final json = jsonObject(
        await operations.identity.request(
          'POST',
          c.path,
          body: c.body,
          headers: {'Idempotency-Key': c.key},
        ),
      );
      final receipt = MainCashReceipt.fromJson(
        json,
        MainCashAttempt(
          orderId: c.subjectId,
          branchId: branchId,
          cashierId: c.actorId,
          amount: c.body['amount'] as int,
          tendered: c.body['amountTendered'] as int,
          transfer: c.kind == PendingKind.takeawayTransfer,
        ),
      );
      await journal.remove(c.id);
      takeawayNotice = c.kind == PendingKind.takeawayTransfer
          ? 'Hệ thống đã ghi nhận chuyển khoản ${formatVnd(receipt.tendered - receipt.change)}.'
          : 'Hệ thống đã ghi nhận thu tiền mặt ${formatVnd(receipt.tendered - receipt.change)}${receipt.change > 0 ? ', tiền thối ${formatVnd(receipt.change)}' : ''}.';
      onChanged?.call();
      return true;
    } on SessionExpiredException {
      onExpired?.call();
      return false;
    } on MainBackendException catch (e) {
      if ({400, 403, 409, 422}.contains(e.statusCode) ||
          (c.kind == PendingKind.takeawayTransfer &&
              e.errorCode == 'dependency_unavailable')) {
        await journal.remove(c.id);
        takeawayProblem = e.errorCode == 'dependency_unavailable'
            ? channelOffText
            : e.statusCode == 409 &&
                  e.message == MainBackendClient.genericRefusal
            ? 'Đơn đã thay đổi hoặc đã có giao dịch khác nên hệ thống từ chối. Đã tải lại; kiểm tra đơn.'
            : e.message;
        onChanged?.call();
      }
      return false;
    } catch (_) {
      // No answer, or an answer that does not match what was sent: the money may be recorded. The entry stays.
      return false;
    }
  }

  Future<void> retryTakeaway(String orderId) async {
    final entry = takeawayEntry(orderId);
    if (entry == null || takeawayBusy || isStale(entry)) return;
    takeawayBusy = true;
    takeawayOrderId = orderId;
    takeawayNotice = null;
    takeawayProblem = null;
    _notify();
    try {
      await _sendTakeaway(entry);
    } finally {
      takeawayBusy = false;
      _notify();
    }
  }

  /// What the order says about an unanswered request: paid (the entry is dropped), still unpaid (it can be sent again), or void (the old
  /// request can no longer be used).
  Future<String> _settleTakeaway(PendingCommand entry) async {
    final order = await operations.order(entry.subjectId, resolveActor: false);
    if (order.paymentStatus == 'Paid') {
      await journal.remove(entry.id);
      return 'Đơn đã được hệ thống ghi nhận thanh toán. Không thu lại.';
    }
    if (order.isVoid) {
      _stale.add(entry.id);
      return 'Đơn đã hủy hoặc không còn thu được. Yêu cầu cũ không còn dùng được; bỏ nó.';
    }
    return 'Hệ thống chưa thấy khoản thu nào của đơn. Có thể gửi lại đúng yêu cầu cũ (không tạo giao dịch trùng).';
  }

  Future<void> checkTakeaway(String orderId) async {
    final entry = takeawayEntry(orderId);
    if (entry == null || takeawayBusy) return;
    takeawayBusy = true;
    takeawayOrderId = orderId;
    takeawayNotice = null;
    takeawayProblem = null;
    _notify();
    try {
      takeawayNotice = await _settleTakeaway(entry);
      onChanged?.call();
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      takeawayProblem = 'Chưa đọc được đơn. Kiểm tra kết nối rồi thử lại.';
    } finally {
      takeawayBusy = false;
      _notify();
    }
  }

  // ---- Shift ----

  Future<bool> openShift(int openingCash, String note) {
    final actor = _actorId;
    if (actor == null) return Future.value(false);
    return _startShift(
      PendingCommand(
        kind: PendingKind.shiftOpen,
        actorId: actor,
        branchId: branchId,
        subjectId: 'open',
        label: 'Mở ca thu ngân, tiền đầu ca ${formatVnd(openingCash)}',
        path: '/api/v1/payments/cashier-shifts',
        key: _newKey(),
        body: {
          'branchId': branchId,
          'openingCash': openingCash,
          'note': note.trim(),
        },
      ),
      'Đã mở ca thu ngân.',
    );
  }

  Future<bool> closeShift(JsonObject shift, int counted, String note) {
    final actor = _actorId;
    if (actor == null) return Future.value(false);
    return _startShift(
      PendingCommand(
        kind: PendingKind.shiftClose,
        actorId: actor,
        branchId: branchId,
        subjectId: shift['id'] as String,
        label: 'Kết ca ${shift['code'] ?? ''}, kiểm đếm ${formatVnd(counted)}',
        path: '/api/v1/payments/cashier-shifts/${shift['id']}/close',
        key: _newKey(),
        body: {
          'version': shift['version'],
          'countedCash': counted,
          'note': note.trim(),
        },
      ),
      'Đã kết ca; hệ thống đã ghi số tiền kiểm đếm.',
    );
  }

  Future<bool> _startShift(PendingCommand command, String done) async {
    if (!enabled || shiftBusy) return false;
    if (shiftUncertain) {
      shiftProblem =
          'Còn yêu cầu ca chưa xác minh. Gửi lại đúng yêu cầu cũ hoặc kiểm tra trước.';
      _notify();
      return false;
    }
    shiftBusy = true;
    shiftNotice = null;
    shiftProblem = null;
    _notify();
    try {
      await journal.add(command);
      return await _sendShift(command, done);
    } on JournalWriteException catch (e) {
      shiftProblem = e.toString();
      return false;
    } finally {
      shiftBusy = false;
      _notify();
    }
  }

  Future<bool> retryShift() async {
    final entry = shiftEntry;
    if (entry == null || shiftBusy) return false;
    shiftBusy = true;
    shiftNotice = null;
    shiftProblem = null;
    _notify();
    try {
      return await _sendShift(entry, 'Hệ thống đã xác nhận yêu cầu ca trước.');
    } finally {
      shiftBusy = false;
      _notify();
    }
  }

  Future<bool> _sendShift(PendingCommand c, String done) async {
    if (_actorId != c.actorId) {
      shiftProblem =
          'Cần đăng nhập đúng nhân viên đã gửi yêu cầu này để kiểm tra lại.';
      return false;
    }
    try {
      final row = jsonObject(
        await operations.identity.request(
          'POST',
          c.path,
          body: c.body,
          headers: {'Idempotency-Key': c.key},
        ),
      );
      if (row['branchId'] != branchId) {
        throw const FormatException('Ca không thuộc chi nhánh này.');
      }
      await journal.remove(c.id);
      shiftNotice = done;
      onChanged?.call();
      return true;
    } on SessionExpiredException {
      onExpired?.call();
      return false;
    } on MainBackendException catch (e) {
      if ({400, 403, 404, 409, 422}.contains(e.statusCode)) {
        await journal.remove(c.id);
        shiftProblem = e.statusCode == 409
            ? 'Ca đã thay đổi (có thể đã mở hoặc đã kết ở nơi khác). Đã tải lại.'
            : e.message;
        onChanged?.call();
      } else {
        shiftProblem =
            'Chưa nhận được phản hồi nên chưa biết yêu cầu ca đã được ghi hay chưa. Gửi lại đúng yêu cầu cũ; không tạo yêu cầu mới.';
      }
      return false;
    } catch (_) {
      shiftProblem =
          'Chưa nhận được phản hồi nên chưa biết yêu cầu ca đã được ghi hay chưa. Gửi lại đúng yêu cầu cũ; không tạo yêu cầu mới.';
      return false;
    }
  }

  // ---- Recovered entries (found in the journal after a restart) ----

  /// Reads the Backend and settles an entry if the Backend shows what happened. Never sends a write.
  Future<void> checkEntry(PendingCommand entry) async {
    if (recoveryBusy) return;
    recoveryBusy = true;
    recoveryNotice = null;
    recoveryProblem = null;
    _notify();
    try {
      switch (entry.kind) {
        case PendingKind.cash || PendingKind.transfer || PendingKind.qrCreate:
          recoveryNotice = await _settle(
            entry,
            await _readBill(entry.subjectId),
          );
        case PendingKind.shiftOpen:
          final rows = await shifts.shifts();
          final open = rows.any(
            (r) => r['cashierId'] == entry.actorId && r['status'] == 'OPEN',
          );
          if (open) {
            await journal.remove(entry.id);
            recoveryNotice =
                'Hệ thống cho thấy bạn đang có ca mở. Yêu cầu mở ca đã có hiệu lực.';
          } else {
            recoveryNotice =
                'Hệ thống chưa thấy ca mở. Có thể gửi lại đúng yêu cầu cũ.';
          }
        case PendingKind.shiftClose:
          final rows = await shifts.shifts();
          final closed = rows.any(
            (r) => r['id'] == entry.subjectId && r['status'] == 'CLOSED',
          );
          if (closed) {
            await journal.remove(entry.id);
            recoveryNotice =
                'Hệ thống cho thấy ca đã kết. Yêu cầu kết ca đã có hiệu lực.';
          } else {
            recoveryNotice =
                'Hệ thống chưa thấy ca được kết. Có thể gửi lại đúng yêu cầu cũ.';
          }
        case PendingKind.takeawayCash || PendingKind.takeawayTransfer:
          recoveryNotice = await _settleTakeaway(entry);
        case PendingKind.order:
          recoveryNotice =
              'Hệ thống không tra được đơn theo mã yêu cầu. Mở bill của bàn để xem đơn đã có chưa, rồi gửi lại hoặc bỏ yêu cầu này.';
      }
      onChanged?.call();
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      recoveryProblem = 'Chưa đọc được dữ liệu. Kiểm tra kết nối rồi thử lại.';
    } finally {
      recoveryBusy = false;
      _notify();
    }
  }

  /// Sends a recovered cash/shift entry again, verbatim. (Orders go through the order controller.)
  Future<void> resendEntry(PendingCommand entry) async {
    if (recoveryBusy || isStale(entry)) return;
    recoveryBusy = true;
    recoveryNotice = null;
    recoveryProblem = null;
    _notify();
    try {
      switch (entry.kind) {
        case PendingKind.cash || PendingKind.transfer || PendingKind.qrCreate:
          billSessionId = entry.subjectId;
          await _sendBill(entry);
          recoveryNotice = billNotice;
          recoveryProblem = billProblem;
        case PendingKind.shiftOpen || PendingKind.shiftClose:
          await _sendShift(entry, 'Hệ thống đã xác nhận yêu cầu ca trước.');
          recoveryNotice = shiftNotice;
          recoveryProblem = shiftProblem;
        case PendingKind.takeawayCash || PendingKind.takeawayTransfer:
          takeawayOrderId = entry.subjectId;
          await _sendTakeaway(entry);
          recoveryNotice = takeawayNotice;
          recoveryProblem = takeawayProblem;
        case PendingKind.order:
          break;
      }
    } finally {
      recoveryBusy = false;
      _notify();
    }
  }

  /// The cashier checked and decided the request did not happen: it is forgotten, so a new one can be made.
  Future<void> discardEntry(PendingCommand entry) async {
    await journal.remove(entry.id);
    _stale.remove(entry.id);
    recoveryNotice = 'Đã bỏ yêu cầu chưa xác minh.';
    recoveryProblem = null;
    onChanged?.call();
    _notify();
  }

  @override
  void dispose() {
    _disposed = true;
    journal.removeListener(_notify);
    super.dispose();
  }
}
