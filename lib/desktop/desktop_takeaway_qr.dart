import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../repositories/main_operations_repository.dart';
import '../repositories/main_takeaway_qr_repository.dart';

/// The payOS QR of the takeaway order on screen, through the Backend's staff takeaway QR contract (the one Mobile uses).
///
/// The Backend keeps one QR attempt per order and the request key is fixed per order and cashier, so asking again after a lost answer finds
/// the same QR instead of making a second one: no recovery journal entry is needed. Only the Backend (which asks payOS) says that the money
/// arrived; this class reads and relays. Leaving the order does not cancel the QR.
class DesktopTakeawayQr extends ChangeNotifier {
  DesktopTakeawayQr({
    required this.operations,
    required this.branchId,
    this.onPaid,
    this.onExpired,
  });

  final MainOperationsRepository operations;
  final String branchId;

  /// The Backend confirmed the QR payment: the order, totals and shift are read again.
  final VoidCallback? onPaid;
  final VoidCallback? onExpired;

  MainTakeawayQrRepository? _repo;
  String? _orderId;
  bool _createAsked = false;
  bool _paidSignalled = false;
  bool _polling = false;
  bool _disposed = false;

  /// What the last QR action said about the order on screen.
  String? notice;

  /// True while a quiet check runs, so the screen does not flash a progress bar every few seconds.
  bool get polling => _polling;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The QR of order [id], only while that order is the one on screen.
  MainTakeawayQrRepository? of(String id) => _orderId == id ? _repo : null;

  bool busy(String id) => of(id)?.busy ?? false;

  /// A QR is being made, waits for the customer or could not be told: cash and transfer are not offered until it is settled or cancelled
  /// (the Backend would take cash for it, and the customer could then pay the QR too). A read that failed before any QR was asked for
  /// blocks nothing. A QR that payOS reported as failed blocks nothing either: it holds no money, and it has no way to be released.
  bool blocks(String id) {
    final repo = of(id);
    if (repo == null) return false;
    if (repo.creating) return true;
    if (repo.snapshot == null) return _createAsked && repo.error != null;
    return repo.snapshot!['attempt'] != null &&
        {'Pending', 'Unknown'}.contains(repo.state);
  }

  /// Whether the QR panel is on screen for order [id]: a QR that blocks, or one that payOS reported as failed.
  bool showsPanel(String id) => blocks(id) || of(id)?.state == 'Failed';

  /// Whether the QR of order [id] was cancelled and no new one can be made (an older Backend allows one QR per order): the cashier is told why
  /// the button is gone. With a Backend that allows a new QR, the QR button is simply offered again.
  bool releasedForGood(String id) {
    final repo = of(id);
    return repo != null && repo.released && !repo.canCreate;
  }

  /// Whether "QR payOS" is offered for order [id]: the Backend says the channel is on and no QR was ever made for it.
  bool canCreate(String id) => of(id)?.canCreate ?? false;

  void dismiss() {
    notice = null;
    _notify();
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on SessionExpiredException {
      onExpired?.call();
    }
  }

  void _drop() {
    _repo?.removeListener(_notify);
    _repo?.dispose();
    _repo = null;
    _createAsked = false;
    _paidSignalled = false;
    notice = null;
  }

  /// The order on screen is gone (or none is chosen).
  void unbind() {
    _drop();
    _orderId = null;
    _notify();
  }

  /// The order on screen was read. An order that can still be collected gets its QR read (a QR made earlier, even before a restart,
  /// shows again); any other order has none to show.
  Future<void> bind(MainOrder order) async {
    if (_disposed) return;
    if (_orderId != order.id) {
      _drop();
      _orderId = order.id;
    }
    if (!order.canCollectCash) {
      _repo?.removeListener(_notify);
      _repo?.dispose();
      _repo = null;
      _notify();
      return;
    }
    final repo = _repo ??= _open(order.id);
    if (repo.state == 'Pending' || repo.busy) return;
    await _run(repo.refresh);
    _checkPaid(repo);
  }

  MainTakeawayQrRepository _open(String orderId) => MainTakeawayQrRepository(
    operations.identity,
    orderId,
    branchId,
    providerCode: 'PayOS',
  )..addListener(_notify);

  /// Tells the cashier once, per QR, that the Backend confirmed it (the order is read again by [onPaid], which reads this class again).
  void _checkPaid(MainTakeawayQrRepository repo) {
    if (repo.state != 'Confirmed' || _disposed || _paidSignalled) return;
    _paidSignalled = true;
    notice = 'Hệ thống đã xác nhận khách thanh toán bằng QR.';
    _notify();
    onPaid?.call();
  }

  /// Makes the QR of [order]. A lost answer leaves the screen saying the result is not known; "Kiểm tra lại" then finds the same QR.
  Future<void> create(MainOrder order) async {
    final repo = of(order.id);
    if (repo == null || !repo.canCreate) return;
    _createAsked = true;
    notice = null;
    await _run(repo.create);
    _checkPaid(repo);
  }

  Future<void> refresh(String id) async {
    final repo = of(id);
    if (repo == null || repo.busy) return;
    notice = null;
    await _run(repo.refresh);
    _checkPaid(repo);
  }

  /// A quiet check of a waiting QR (the Backend asks payOS). A check that fails leaves the QR on screen; the cashier's own
  /// "Đối soát với payOS" shows the failure.
  Future<void> poll(String id) async {
    final repo = of(id);
    if (_polling || repo == null || repo.busy || repo.state != 'Pending') {
      return;
    }
    _polling = true;
    final before = repo.snapshot;
    try {
      await _run(repo.queryProvider);
      if (repo.snapshot == null && before != null) {
        repo.snapshot = before;
        repo.error = null;
      }
    } finally {
      _polling = false;
      _notify();
    }
    _checkPaid(repo);
  }

  /// The cashier asked to reconcile with payOS now.
  Future<void> query(String id) async {
    final repo = of(id);
    if (repo == null || repo.busy) return;
    notice = null;
    await _run(repo.queryProvider);
    if (repo.state == 'Pending' && repo.error == null) {
      notice = 'payOS chưa ghi nhận thanh toán. Tiếp tục chờ.';
      _notify();
    }
    _checkPaid(repo);
  }

  /// Cancels the unpaid QR. The Backend asks payOS first and keeps the QR unless payOS confirms nothing was paid.
  Future<void> cancel(String id) async {
    final repo = of(id);
    if (repo == null || !repo.canCancelQr) return;
    notice = null;
    await _run(repo.cancelQr);
    if (repo.released) {
      notice = repo.canCreate
          ? 'Đã hủy QR payOS. Có thể tạo QR mới, hoặc thu tiền mặt / chuyển khoản.'
          : 'Đã hủy QR payOS. Có thể thu tiền mặt hoặc chuyển khoản.';
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _drop();
    super.dispose();
  }
}
