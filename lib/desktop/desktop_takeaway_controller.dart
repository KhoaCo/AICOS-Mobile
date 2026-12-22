import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../models/main_settlement.dart';
import '../models/main_takeaway_summary.dart';
import '../repositories/main_operations_repository.dart';
import '../services/main_backend_client.dart';
import 'desktop_takeaway_qr.dart';

/// The note of a counter order ("Đơn tại quầy"): the Backend has no order type for it, so the note says so, with the customer's name on a
/// second line when one was given.
String counterNote(String name) =>
    name.isEmpty ? counterLabel : '$counterLabel\n$_pickupPrefix$name';

/// The note of a takeaway or counter order: what it is (counter only), the name it was taken under and the phone the customer gave, one
/// per line. Null when there is nothing to say (a takeaway order with neither name nor phone).
String? takeawayNote({
  required bool counter,
  required String name,
  String phone = '',
  String email = '',
}) {
  final lines = [
    if (counter) counterLabel,
    if (name.isNotEmpty) '$_pickupPrefix$name',
    if (phone.isNotEmpty) '$_phonePrefix$phone',
    if (email.isNotEmpty) '$_emailPrefix$email',
  ];
  return lines.isEmpty ? null : lines.join('\n');
}

/// The phone the customer gave at the counter, written in the note of the order. Null when there is none.
String? phoneFromNote(String? note) {
  for (final line in (note ?? '').split('\n')) {
    final l = line.trim();
    if (l.startsWith(_phonePrefix) && l.length > _phonePrefix.length) {
      return l.substring(_phonePrefix.length).trim();
    }
  }
  return null;
}

const counterLabel = 'Đơn tại quầy';
const _pickupPrefix = 'Tên nhận hàng: ';
const _phonePrefix = 'SĐT: ';
const _emailPrefix = 'Email: ';

/// The email the customer gave at the counter, written in the note of the order. Null when there is none.
String? emailFromNote(String? note) {
  for (final line in (note ?? '').split('\n')) {
    final l = line.trim();
    if (l.startsWith(_emailPrefix) && l.length > _emailPrefix.length) {
      return l.substring(_emailPrefix.length).trim();
    }
  }
  return null;
}

/// Whether a note is the one of a counter order ("Đơn tại quầy").
bool isCounterNote(String? note) =>
    note?.trim().startsWith(counterLabel) ?? false;

/// The name a takeaway order was taken under: the counter writes it into the order's note ("Tại quầy" for a counter order with no name).
/// Null when the note has neither.
String? pickupNameFromNote(String? note) {
  final text = note?.trim();
  if (text == null) return null;
  for (final line in text.split('\n')) {
    final l = line.trim();
    if (l.startsWith(_pickupPrefix) && l.length > _pickupPrefix.length) {
      return l.substring(_pickupPrefix.length);
    }
  }
  return isCounterNote(text) ? 'Tại quầy' : null;
}

/// The takeaway orders of the branch on the real Backend: the list, a short summary, one order in detail with its settlement, and handing
/// the drinks over. Everything here is a read except [deliver]. Cash and transfer are moved by `DesktopPaymentController.collectTakeaway`,
/// which is journaled; the payOS QR of the order on screen is [qr]; this controller only shows what the Backend says.
class DesktopTakeawayController extends ChangeNotifier {
  DesktopTakeawayController({
    required this.operations,
    required this.branchId,
    this.onExpired,
    this.onPaid,
  }) {
    qr = DesktopTakeawayQr(
      operations: operations,
      branchId: branchId,
      onExpired: onExpired,
      onPaid: onPaid,
    )..addListener(_notify);
  }

  final MainOperationsRepository operations;
  final String branchId;
  final VoidCallback? onExpired;

  /// The payOS QR of a takeaway order was confirmed by the Backend: the totals, the shift and the list are read again.
  final VoidCallback? onPaid;

  /// The payOS QR of the order on screen.
  late final DesktopTakeawayQr qr;

  List<MainOrder> orders = const [];
  MainTakeawaySummary? summary;
  bool loading = false;
  String? error;

  /// Only orders still being worked on (default), or everything the Backend returned (last 30).
  bool onlyOpen = true;

  String? selectedId;
  MainOrder? detail;
  MainSettlement? settlement;
  bool detailLoading = false;
  String? detailMessage;

  /// Names read from the orders themselves: the Backend's list carries no note, so a name is read once per order and kept.
  final _names = <String, String>{};

  String? nameOf(MainOrder order) =>
      pickupNameFromNote(order.note) ??
      (_names[order.id]?.isEmpty ?? true ? null : _names[order.id]);

  bool delivering = false;
  String? deliverNotice;
  String? deliverProblem;

  int _generation = 0;
  int _detailGeneration = 0;
  bool _disposed = false;
  bool _liveBusy = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool _isOpen(MainOrder o) =>
      !o.isVoid &&
      o.status != 'Completed' &&
      !(o.paymentStatus == 'Paid' && o.deliveredAt != null);

  List<MainOrder> get shown => [
    for (final o in orders)
      if (!onlyOpen || _isOpen(o)) o,
  ];

  void setOnlyOpen(bool value) {
    if (onlyOpen == value) return;
    onlyOpen = value;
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
      if (e.statusCode == 403) {
        return 'Tài khoản không đủ quyền xem đơn mang về.';
      }
      return e.message;
    }
    if (e is AuthenticationException) return e.message;
    return 'Chưa tải được đơn mang về đã xác minh. Kiểm tra kết nối và thử lại.';
  }

  /// Reads the list and the summary (and the open order again). [quiet] keeps what is on screen while it reads and when it fails.
  Future<void> load({bool quiet = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (!quiet) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final result = await Future.wait<Object?>([
        operations.orders(branchId, type: 'Takeaway'),
        operations.takeawaySummary(branchId).catchError((Object _) => null),
      ]);
      if (_disposed || generation != _generation) return;
      orders = [
        for (final o in result[0] as List<MainOrder>)
          if (o.type == 'Takeaway' && o.branchId == branchId) o,
      ];
      summary = result[1] as MainTakeawaySummary?;
      error = null;
      await _readNames();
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

  /// Reads the names of orders whose list row has none (five at a time); an order read that fails is left for the next load.
  Future<void> _readNames() async {
    final missing = [
      for (final o in orders)
        if (pickupNameFromNote(o.note) == null && !_names.containsKey(o.id)) o,
    ];
    for (var i = 0; i < missing.length; i += 5) {
      await Future.wait(
        missing.skip(i).take(5).map((o) async {
          try {
            final full = await operations.order(o.id, resolveActor: false);
            _names[o.id] = pickupNameFromNote(full.note) ?? '';
          } on SessionExpiredException {
            rethrow;
          } catch (_) {
            // Not read now; tried again at the next load.
          }
        }),
      );
    }
  }

  /// A read triggered by the live connection or a wake: replaces the list when it succeeds, leaves it alone when it fails.
  Future<void> refreshLive() async {
    if (_disposed || loading || _liveBusy) return;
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
    detailMessage = null;
    deliverNotice = null;
    deliverProblem = null;
    if (id == null) qr.unbind();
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
      detailMessage = null;
      _notify();
    }
    try {
      final read = await operations.order(id, resolveActor: false);
      if (read.type != 'Takeaway' || read.branchId != branchId) {
        throw const FormatException('Đơn không thuộc quầy mang về này.');
      }
      MainSettlement? snapshot;
      try {
        snapshot = await operations.settlement(id, branchId);
      } on MainBackendException {
        snapshot =
            null; // The settlement is extra information: the order still shows.
      }
      if (_disposed || generation != _detailGeneration) return;
      detail = read;
      _names[read.id] = pickupNameFromNote(read.note) ?? '';
      settlement = snapshot;
      detailMessage = null;
      unawaited(qr.bind(read));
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

  void dismissDeliver() {
    deliverNotice = null;
    deliverProblem = null;
    _notify();
  }

  /// Hands the drinks over. The Backend decides whether the order is ready; the order is read again afterwards, so the screen shows what
  /// the Backend now says (and, when no answer came back, whether the hand-over was recorded anyway).
  Future<bool> deliver(MainOrder order) async {
    if (delivering || !order.canDeliver) return false;
    delivering = true;
    deliverNotice = null;
    deliverProblem = null;
    _notify();
    var ok = false;
    try {
      await operations.deliver(order.id);
      ok = true;
      deliverNotice = 'Đã giao món của đơn ${order.code}.';
    } on SessionExpiredException {
      onExpired?.call();
    } on MainBackendException catch (e) {
      final code = e.statusCode;
      final definite = code != null && code < 500 && code != 408 && code != 429;
      deliverProblem = definite
          ? (code == 409
                ? 'Đơn đã thay đổi hoặc đã được giao. Đã tải lại; kiểm tra đơn.'
                : e.message)
          : 'Chưa nhận được phản hồi từ hệ thống. Đã đọc lại đơn để xem việc giao món có được ghi nhận không.';
    } on AuthenticationException catch (e) {
      deliverProblem = e.message;
    } catch (_) {
      deliverProblem =
          'Chưa nhận được phản hồi từ hệ thống. Đã đọc lại đơn để xem việc giao món có được ghi nhận không.';
    }
    try {
      // Whatever the answer, show what the Backend says now.
      await load(quiet: true);
      final now = detail;
      if (!ok && now != null && now.id == order.id && now.deliveredAt != null) {
        deliverProblem = null;
        deliverNotice =
            'Hệ thống cho thấy đơn ${order.code} đã được giao món (phản hồi bị mất nhưng việc giao đã được ghi nhận).';
        ok = true;
      }
    } finally {
      delivering = false;
      _notify();
    }
    return ok;
  }

  @override
  void dispose() {
    _disposed = true;
    qr.dispose();
    super.dispose();
  }
}
