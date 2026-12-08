import 'dart:math';

import '../models/authentication_models.dart';
import '../models/main_cup_serving.dart';
import '../models/main_operations.dart';
import '../repositories/main_barista_repository.dart';
import '../repositories/main_cup_serving_repository.dart';
import '../repositories/main_operations_repository.dart';
import '../services/main_backend_client.dart';
import 'kds_source.dart';

/// The Barista workspace on the real Backend, built from the repositories the phone app already uses (no desktop-only contract):
/// the queue and tickets of `MainBaristaRepository`, accept and idempotent retry of `BaristaTicketRepository`, the status update of
/// `MainOperationsRepository.updateKitchen`, and the cup commands of `MainCupServingRepository`.
///
/// Reading never prints, accepts or finishes anything. A command without an answer keeps its key and body; nothing else is sent until it is
/// retried verbatim or the ticket is re-read.
class MainKdsSource implements KdsSource {
  MainKdsSource(this.operations, this.branchId)
    : _list = MainBaristaRepository(operations, branchId, pageSize: pageSize),
      _cupsApi = MainCupServingRepository(operations.identity);

  /// A read asks for this many tickets, and a screen read follows on through [maxPages] pages, so the screen holds every open ticket
  /// of a normal day and the "more tickets" warning shows only when there really are more than that.
  static const pageSize = 100;
  static const maxPages = 3;

  final MainOperationsRepository operations;
  final String branchId;
  final MainBaristaRepository _list;
  final MainCupServingRepository _cupsApi;
  final Map<String, BaristaTicketRepository> _tickets = {};
  MainCupIntent? _cupIntent;
  ({String path, String key, String actorId, Map<String, dynamic> body})?
  _pendingAccept;

  @override
  Future<List<KdsTicket>> fetch() async {
    await _list.load();
    _throwIfListFailed();
    // Every read starts again from the newest ticket, so a page the person loaded by hand would be lost at the next live refresh and the
    // warning would come back at once. Reading the next pages here keeps the whole list on screen.
    for (var page = 1; page < maxPages && _list.hasMore; page++) {
      await _list.load(append: true);
      _throwIfListFailed();
    }
    return _rows();
  }

  @override
  bool get hasMore => _list.hasMore;

  @override
  Future<List<KdsTicket>> fetchMore() async {
    await _list.load(append: true);
    _throwIfListFailed();
    return _rows();
  }

  List<KdsTicket> _rows() => [
    for (final t in _list.tickets) KdsTicket.fromBarista(t),
  ];

  void _throwIfListFailed() {
    if (_list.error != null) throw StateError(_list.error!);
  }

  BaristaTicketRepository _repo(String id) =>
      _tickets.putIfAbsent(id, () => BaristaTicketRepository(operations, id));

  @override
  Future<KdsTicket> detail(String id) async {
    final repo = _repo(id);
    await repo.refresh();
    final detail = repo.detail;
    if (repo.error != null || detail == null) {
      throw StateError(repo.error ?? 'no detail');
    }
    return KdsTicket(detail);
  }

  @override
  Future<MainCupSnapshot?> cups(KdsTicket ticket) async =>
      ticket.ticket.mode == 'CupV1'
      ? _cupsApi.load(ticket.ticket.orderId)
      : null;

  @override
  Future<void> accept(KdsTicket ticket, {required String actorName}) =>
      _ticketCommand(ticket, 'accept', {
        'expectedStatus': ticket.ticket.status,
        'expectedRemakeCount': ticket.ticket.cycle,
      });

  @override
  bool get supportsPrinting => true;

  @override
  Future<JsonObject> preview(String jobId) async => jsonObject(
    await operations.identity.request(
      'GET',
      '/api/v1/kitchen/barista/print-jobs/${Uri.encodeComponent(jobId)}/preview',
    ),
  );

  @override
  Future<void> requestLabels(KdsTicket ticket, List<JsonObject> selection) =>
      _ticketCommand(ticket, 'labels', {'items': selection});

  @override
  Future<void> reprintSlip(
    KdsTicket ticket,
    JsonObject job,
  ) => _ticketCommand(ticket, 'reprint-slip', {
    'reprintOf': job['id'],
    // A job whose result was never verified may already have printed; the Backend needs the cashier's acknowledgement of that risk.
    'confirmUnknownRisk': job['status'] == 'UNKNOWN',
  });

  /// One idempotent command on a ticket (accept, labels, reprint). One key and one body per command, kept until the Backend answers: a
  /// lost answer is retried verbatim, never re-created, and nothing else is sent meanwhile.
  Future<void> _ticketCommand(
    KdsTicket ticket,
    String command,
    Map<String, dynamic> body,
  ) async {
    final user = operations.identity.user;
    if (user?.canPrepare != true || user?.mustChangePassword != false) {
      throw const AuthenticationException(
        'Tài khoản chưa đủ quyền hoặc cần đổi mật khẩu trước.',
      );
    }
    final pending = _pendingAccept ??= (
      path:
          '/api/v1/kitchen/barista/tickets/${Uri.encodeComponent(ticket.id)}/$command',
      key: _newKey(),
      actorId: user!.id,
      body: Map<String, dynamic>.unmodifiable(body),
    );
    await _sendAccept(pending);
  }

  Future<void> _sendAccept(
    ({String path, String key, String actorId, Map<String, dynamic> body})
    pending,
  ) async {
    if (operations.identity.user?.id != pending.actorId) {
      _pendingAccept = null;
      throw const AuthenticationException(
        'Cần đăng nhập đúng nhân viên đã gửi yêu cầu để kiểm tra lại.',
      );
    }
    try {
      await operations.identity.request(
        'POST',
        pending.path,
        body: pending.body,
        headers: {'Idempotency-Key': pending.key},
      );
      _pendingAccept = null;
    } on MainBackendException catch (e) {
      if ({400, 401, 403, 404, 409, 422}.contains(e.statusCode)) {
        _pendingAccept = null;
        if (e.statusCode == 401) throw const SessionExpiredException();
        throw KdsConflict(
          e.statusCode == 409
              ? (pending.path.endsWith('/accept')
                    ? 'Phiếu đã thay đổi hoặc người khác đã tiếp nhận. Đã tải lại để kiểm tra.'
                    : 'Phiếu đã thay đổi hoặc lệnh in đang xử lý. Đã tải lại để kiểm tra.')
              : e.message,
        );
      }
      throw const KdsUncertain();
    } on SessionExpiredException {
      _pendingAccept = null;
      rethrow;
    } catch (_) {
      throw const KdsUncertain(
        'Mất kết nối. Chưa xác minh được yêu cầu; không tạo yêu cầu mới.',
      );
    }
  }

  static String _newKey() => List.generate(
    24,
    (_) => Random.secure().nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();

  @override
  Future<void> markReady(KdsTicket ticket) async {
    try {
      await operations.updateKitchen(
        ticket.id,
        'ReadyForPickup',
        expectedStatus: ticket.ticket.status,
        expectedRemakeCount: ticket.ticket.cycle,
      );
    } on MainBackendException catch (e) {
      // 409: the ticket moved on (somebody else finished it, or it was remade). The conditional update never overwrote anything.
      if (e.statusCode == 409) throw const KdsConflict();
      rethrow;
    }
  }

  @override
  Future<void> cupAction(MainCup cup, String action) async {
    final user = operations.identity.user;
    if (user == null) throw const SessionExpiredException();
    // The same intent is kept until it gets an answer, so a lost reply is retried with the same key.
    final intent = _cupIntent ??= MainCupIntent(
      cup,
      action,
      '${DateTime.now().microsecondsSinceEpoch}-${Random.secure().nextInt(1 << 30)}',
      actorId: user.id,
    );
    await _runCup(intent);
  }

  Future<void> _runCup(MainCupIntent intent) async {
    try {
      await _cupsApi.execute(intent);
      _cupIntent = null;
    } on MainBackendException catch (e) {
      if ({400, 401, 403, 404, 409, 422}.contains(e.statusCode)) {
        _cupIntent = null;
        if (e.statusCode == 401) throw const SessionExpiredException();
        throw KdsConflict(
          e.statusCode == 409
              ? 'Ly đã thay đổi hoặc người khác đã xử lý. Đã tải lại để kiểm tra.'
              : e.message,
        );
      }
      throw const KdsUncertain(
        'Chưa xác minh được kết quả thao tác ly. Gửi lại đúng yêu cầu cũ.',
      );
    } on AuthenticationException {
      // Another employee signed in meanwhile: the old intent must not be replayed.
      _cupIntent = null;
      rethrow;
    } on SessionExpiredException {
      _cupIntent = null;
      rethrow;
    } catch (_) {
      throw const KdsUncertain(
        'Mất kết nối. Chưa xác minh được thao tác ly; không tạo yêu cầu mới.',
      );
    }
  }

  @override
  bool get hasUncertain => _cupIntent != null || _pendingAccept != null;

  @override
  Future<void> retryUncertain() async {
    final intent = _cupIntent;
    if (intent != null) {
      await _runCup(intent);
      return;
    }
    final accept = _pendingAccept;
    if (accept != null) await _sendAccept(accept);
  }

  @override
  void dispose() {
    _list.dispose();
    for (final repo in _tickets.values) {
      repo.dispose();
    }
  }
}
