import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_cup_serving.dart';
import '../models/main_operations.dart';
import 'kds_source.dart';

enum KdsColumn {
  waiting('Chờ tiếp nhận'),
  brewing('Đang pha'),
  ready('Sẵn sàng');

  const KdsColumn(this.label);
  final String label;
}

/// A quick narrowing of the queue next to the table filter and the search: every ticket, the ones this barista accepted, the ones being
/// remade, and the ones that have waited long.
enum KdsQuick {
  all('Tất cả'),
  mine('Của tôi'),
  remake('Làm lại'),
  late('Chờ lâu');

  const KdsQuick(this.label);
  final String label;
}

/// Which days of tickets the board shows. The Backend queue keeps a ticket until it is served, so tickets nobody closed pile up from one
/// day to the next; the board opens on today and says how many more there are in the other ranges.
enum KdsDay {
  today('Hôm nay'),
  yesterday('Hôm qua'),
  week('7 ngày'),
  all('Mọi ngày'),
  picked('Chọn ngày');

  const KdsDay(this.label);
  final String label;
}

/// A ticket that moved to another table while the Barista screen was open: the order [code] left table [from] and is now at [to].
class KdsTableChange {
  const KdsTableChange({
    required this.ticketId,
    required this.code,
    required this.from,
    required this.to,
    required this.at,
  });
  final String ticketId, code, from, to;
  final DateTime at;
}

/// A ticket that was on the screen and was cancelled meanwhile (the guest or the cashier cancelled the order): the order [code] for
/// [location] is no longer to be made. It stays as a slip until the barista says they have seen it, so a drink already started is not
/// served by mistake and the ticket does not just vanish.
class KdsCancelSlip {
  const KdsCancelSlip({
    required this.ticketId,
    required this.code,
    required this.location,
    required this.at,
  });
  final String ticketId, code, location;
  final DateTime at;
}

/// Drinks taken off a ticket that is still on the screen: the cashier cancelled some lines of the order while it was waiting, so the
/// Backend made the ticket smaller. The ticket keeps its place; only what was taken off is shown, until the barista says they have seen
/// it, so a drink that is no longer ordered is not made.
class KdsLineCancelSlip {
  const KdsLineCancelSlip({
    required this.ticketId,
    required this.code,
    required this.location,
    required this.lines,
    required this.at,
  });
  final String ticketId, code, location;

  /// What was taken off: the drink's name and how many.
  final List<({String name, int quantity})> lines;
  final DateTime at;

  String get text =>
      [for (final l in lines) '${l.quantity} ${l.name}'].join(', ');
}

/// The drinks of a list row, by product and note, with their names: what a smaller ticket is compared with.
Map<String, ({String name, int quantity})> kdsLinesOf(KdsTicket t) {
  // A list row of the Backend carries the lines inside the ticket; a ticket read in full (and the Demo kitchen) carries them beside it.
  final items = t.items.isNotEmpty ? t.items : t.ticket.data['items'];
  final lines = <String, ({String name, int quantity})>{};
  if (items is! List) return lines;
  for (final item in items) {
    if (item is! Map) continue;
    final note = (item['note'] as String? ?? '').trim();
    final key = '${item['productId']}|$note';
    final quantity = (item['quantity'] as num? ?? 0).toInt();
    final name = (item['productName'] as String? ?? 'Món').trim();
    final had = lines[key];
    lines[key] = (
      name: note.isEmpty ? name : '$name ($note)',
      quantity: (had?.quantity ?? 0) + quantity,
    );
  }
  return lines;
}

/// State of the Barista workspace. It lives above the layout widgets, so resizing (one column to three, list to list + detail) keeps the
/// selected ticket, the filters and any message. Every command runs once at a time, checks the status/cycle it was read with, and a command
/// without an answer blocks every other command until it is settled (retried with the same key, or the ticket re-read).
class DesktopKdsController extends ChangeNotifier {
  DesktopKdsController({
    required this.source,
    required this.actorName,
    this.actorId,
    DateTime Function()? now,
    this.onExpired,
  }) : _now = now ?? DateTime.now;

  final KdsSource source;
  final String actorName;

  /// The signed-in person's id, to tell which tickets they accepted; without it the name is compared.
  final String? actorId;
  final DateTime Function() _now;

  /// A ticket that has waited this long since it was created, and is not ready yet, counts as "Chờ lâu".
  static const lateAfter = Duration(minutes: 10);

  /// The sign-in ended (expired or revoked token): the app goes back to the sign-in screen.
  final VoidCallback? onExpired;

  List<KdsTicket> tickets = const [];
  bool loading = false;
  bool busy = false;
  bool detailLoading = false;
  String? error;
  String? notice;

  /// The last command was refused or did not finish. The list was already re-read, so this only explains; it never locks the buttons.
  String? problem;

  /// A command was sent and nothing came back: only [retryUncertain] (same key and body) or a re-read can settle it.
  String? uncertain;
  String? selectedId;
  KdsTicket? _detail;
  MainCupSnapshot? cups;
  String? cupsError;
  KdsColumn column = KdsColumn.waiting;
  String? tableFilter;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool get hasMore => source.hasMore;

  KdsColumn? columnOf(KdsTicket t) {
    final status = t.ticket.status;
    if (status == 'ReadyForPickup') return KdsColumn.ready;
    if (status == 'Brewing' && t.ticket.acceptance != null) {
      return KdsColumn.brewing;
    }
    if (status == 'Pending' || status == 'Brewing') return KdsColumn.waiting;
    return null;
  }

  /// A trading day starts at this hour (local time), so an order taken just after midnight still belongs to the evening before.
  static const dayStartsAtHour = 4;

  KdsDay day = KdsDay.today;

  /// The date chosen with [KdsDay.picked] (only its year, month and day count).
  DateTime? pickedDate;

  void setDay(KdsDay next) {
    if (day == next) return;
    day = next;
    _notify();
  }

  /// Shows the one day [date] (a day picked in the calendar).
  void pickDate(DateTime date) {
    pickedDate = DateTime(date.year, date.month, date.day);
    day = KdsDay.picked;
    _notify();
  }

  DateTime get _dayStart {
    final now = _now();
    final today = DateTime(now.year, now.month, now.day, dayStartsAtHour);
    return now.isBefore(today)
        ? today.subtract(const Duration(days: 1))
        : today;
  }

  /// The ticket is inside the days [d] shows. One without a creation time cannot be placed, so it is always shown.
  bool _dayMatches(KdsTicket t, KdsDay d) {
    final created = t.createdAt;
    if (created == null) return true;
    final today = _dayStart;
    final (DateTime from, DateTime? to)? range = switch (d) {
      KdsDay.all => null,
      KdsDay.today => (today, null),
      KdsDay.yesterday => (today.subtract(const Duration(days: 1)), today),
      KdsDay.week => (today.subtract(const Duration(days: 6)), null),
      KdsDay.picked => switch (pickedDate) {
        final p? => (
          DateTime(p.year, p.month, p.day, dayStartsAtHour),
          DateTime(p.year, p.month, p.day + 1, dayStartsAtHour),
        ),
        null => null,
      },
    };
    if (range == null) return true;
    return !created.isBefore(range.$1) &&
        (range.$2 == null || created.isBefore(range.$2!));
  }

  /// How many open tickets fall in the days [d], whatever the other filters are.
  int countDay(KdsDay d) => [
    for (final t in tickets)
      if (columnOf(t) != null && _dayMatches(t, d)) t,
  ].length;

  List<String> get tables {
    final seen = <String>{};
    for (final t in tickets) {
      if (!_dayMatches(t, day)) continue;
      seen.add(t.table ?? '');
    }
    final list = seen.toList()..sort();
    return list;
  }

  KdsQuick quick = KdsQuick.all;

  /// What the barista typed to find an order: found in its code or its table.
  String search = '';

  void setQuick(KdsQuick next) {
    if (quick == next) return;
    quick = next;
    _notify();
  }

  void setSearch(String value) {
    if (search == value) return;
    search = value;
    _notify();
  }

  /// The ticket was accepted by the signed-in barista.
  bool isMine(KdsTicket t) => t.acceptedBy(id: actorId, name: actorName);

  bool _isLate(KdsTicket t) {
    final created = t.createdAt;
    return columnOf(t) != KdsColumn.ready &&
        created != null &&
        _now().difference(created) >= lateAfter;
  }

  bool _quickMatches(KdsQuick q, KdsTicket t) => switch (q) {
    KdsQuick.all => true,
    KdsQuick.mine => isMine(t),
    KdsQuick.remake => t.ticket.cycle > 0,
    KdsQuick.late => _isLate(t),
  };

  bool _searchMatches(KdsTicket t) {
    final text = search.trim().toLowerCase();
    return text.isEmpty ||
        t.ticket.code.toLowerCase().contains(text) ||
        t.ticket.location.toLowerCase().contains(text);
  }

  bool _tableMatches(KdsTicket t) =>
      tableFilter == null || (t.table ?? '') == tableFilter;

  /// How many tickets of the queue [q] would show with the table and the search as they are.
  int countQuick(KdsQuick q) => [
    for (final t in tickets)
      if (columnOf(t) != null &&
          _dayMatches(t, day) &&
          _tableMatches(t) &&
          _searchMatches(t) &&
          _quickMatches(q, t))
        t,
  ].length;
  List<KdsTicket> inColumn(KdsColumn c) =>
      [
        for (final t in tickets)
          if (columnOf(t) == c &&
              _dayMatches(t, day) &&
              _tableMatches(t) &&
              _searchMatches(t) &&
              _quickMatches(quick, t))
            t,
      ]..sort(
        (a, b) =>
            (a.createdAt ?? DateTime(0)).compareTo(b.createdAt ?? DateTime(0)),
      );

  int count(KdsColumn c) => inColumn(c).length;

  /// The selected ticket: the fresh detail when it has been read, else the row of the list.
  KdsTicket? get selected {
    final fromList = tickets.where((t) => t.id == selectedId).firstOrNull;
    if (fromList == null) return null;
    final d = _detail;
    return d != null && d.id == selectedId ? d : fromList;
  }

  /// Runs a source call; a sign-in that ended goes back to the sign-in screen.
  Future<T?> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on SessionExpiredException {
      onExpired?.call();
      return null;
    }
  }

  Future<void> load() async {
    if (loading || _disposed) return;
    loading = true;
    error = null;
    _notify();
    try {
      final next = await _guard(source.fetch);
      if (_disposed || next == null) return;
      _trackTables(next);
      _trackReduced(next);
      await _trackCancelled(next);
      if (_disposed) return;
      tickets = next;
      if (tickets.every((t) => t.id != selectedId)) {
        selectedId = null;
        _detail = null;
        cups = null;
      }
    } catch (_) {
      error = 'Không tải được phiếu pha chế. Kiểm tra kết nối rồi thử lại.';
    } finally {
      loading = false;
      _notify();
    }
    if (selectedId != null && error == null) await _loadDetail();
  }

  /// Tickets whose table changed while this screen was open (the cashier moved the session), until the barista says "Đã biết". The list
  /// only holds tickets still in the queue; the first read has nothing to compare with, so it never produces one.
  final List<KdsTableChange> tableChanges = [];

  KdsTableChange? tableChangeOf(String ticketId) =>
      tableChanges.where((c) => c.ticketId == ticketId).firstOrNull;

  void _trackTables(List<KdsTicket> next) {
    final before = {for (final t in tickets) t.id: t};
    final ids = {for (final t in next) t.id};
    tableChanges.removeWhere((c) => !ids.contains(c.ticketId));
    if (before.isEmpty) return;
    for (final t in next) {
      final old = before[t.id]?.table, now = t.table;
      if (old == null || now == null || old == now) continue;
      // A second move of the same ticket keeps the table it first left.
      final first = tableChangeOf(t.id);
      tableChanges.removeWhere((c) => c.ticketId == t.id);
      tableChanges.add(
        KdsTableChange(
          ticketId: t.id,
          code: t.ticket.code,
          from: first?.from ?? old,
          to: now,
          at: first?.at ?? DateTime.now(),
        ),
      );
    }
  }

  void acknowledgeTableChange(String ticketId) {
    tableChanges.removeWhere((c) => c.ticketId == ticketId);
    _notify();
  }

  /// Orders cancelled while this screen was open, until the barista says "Đã biết". The queue only lists open tickets, so a cancelled one
  /// just leaves it; a ticket that left is read once more, and only one the Backend says is cancelled makes a slip (a ticket served
  /// meanwhile, or one pushed off the page, does not). The first read has nothing to compare with, so it never produces one.
  final List<KdsCancelSlip> cancelSlips = [];

  Future<void> _trackCancelled(List<KdsTicket> next) async {
    final ids = {for (final t in next) t.id};
    final gone = [
      for (final t in tickets)
        if (columnOf(t) != null &&
            !ids.contains(t.id) &&
            cancelSlips.every((s) => s.ticketId != t.id))
          t,
    ];
    for (final old in gone) {
      try {
        final now = await _guard(() => source.detail(old.id));
        if (_disposed) return;
        if (now == null || now.ticket.status != 'Cancelled') continue;
        cancelSlips.add(
          KdsCancelSlip(
            ticketId: old.id,
            code: old.ticket.code,
            location: old.ticket.location,
            at: _now(),
          ),
        );
      } catch (_) {
        // Not readable: it is not shown as cancelled, the list is already without it.
      }
    }
  }

  /// Tickets that lost some drinks while this screen was open, until the barista says "Đã biết". A ticket is compared with what the
  /// previous read had for it; the first read has nothing to compare with, so it never produces one. A ticket read without its lines
  /// (an older Backend) is never compared.
  final List<KdsLineCancelSlip> lineCancelSlips = [];

  void _trackReduced(List<KdsTicket> next) {
    final before = {for (final t in tickets) t.id: t};
    for (final t in next) {
      final old = before[t.id];
      if (old == null) continue;
      final was = kdsLinesOf(old), now = kdsLinesOf(t);
      if (was.isEmpty || now.isEmpty) continue;
      final taken = [
        for (final e in was.entries)
          if ((now[e.key]?.quantity ?? 0) < e.value.quantity)
            (
              name: e.value.name,
              quantity: e.value.quantity - (now[e.key]?.quantity ?? 0),
            ),
      ];
      if (taken.isEmpty) continue;
      final earlier = lineCancelSlips
          .where((s) => s.ticketId == t.id)
          .firstOrNull;
      lineCancelSlips.removeWhere((s) => s.ticketId == t.id);
      lineCancelSlips.add(
        KdsLineCancelSlip(
          ticketId: t.id,
          code: t.ticket.code,
          location: t.ticket.location,
          lines: [...?earlier?.lines, ...taken],
          at: _now(),
        ),
      );
    }
  }

  void acknowledgeLineCancel(String ticketId) {
    lineCancelSlips.removeWhere((s) => s.ticketId == ticketId);
    _notify();
  }

  void acknowledgeCancel(String ticketId) {
    cancelSlips.removeWhere((s) => s.ticketId == ticketId);
    _notify();
  }

  bool _quiet = false;

  /// A read triggered by the live connection, the safety poll, a wake or a return to the window. It changes nothing on the Backend and
  /// is quiet: no spinner, no error banner, no change to what is selected, and what is on screen stays if the read fails (the connection
  /// indicator says the data may be old). It is skipped while a command or an explicit load is running.
  Future<void> refreshLive(Set<String> events) async {
    if (_disposed || loading || busy || _quiet) return;
    _quiet = true;
    try {
      final next = await _guard(source.fetch);
      if (_disposed || next == null) return;
      _trackTables(next);
      _trackReduced(next);
      await _trackCancelled(next);
      if (_disposed) return;
      tickets = next;
      if (selectedId != null && tickets.every((t) => t.id != selectedId)) {
        selectedId = null;
        _detail = null;
        cups = null;
      }
      _notify();
      final id = selectedId;
      if (id != null) {
        final fresh = await _guard(() => source.detail(id));
        if (_disposed || selectedId != id || fresh == null) return;
        _detail = fresh;
        if (fresh.ticket.mode == 'CupV1') {
          try {
            cups = await _guard<MainCupSnapshot?>(() => source.cups(fresh));
          } catch (_) {
            // Keep the cups on screen; the next read tries again.
          }
        }
        _notify();
      }
    } catch (_) {
      // Keep what is on screen.
    } finally {
      _quiet = false;
    }
  }

  Future<void> loadMore() async {
    if (loading || !source.hasMore || _disposed) return;
    loading = true;
    _notify();
    try {
      final more = await _guard(source.fetchMore);
      if (more != null && !_disposed) {
        final ids = {for (final t in tickets) t.id};
        tickets = [...tickets, ...more.where((t) => !ids.contains(t.id))];
      }
    } catch (_) {
      error = 'Không tải thêm được phiếu. Thử lại.';
    } finally {
      loading = false;
      _notify();
    }
  }

  void select(String? id) {
    selectedId = id;
    notice = null;
    problem = null;
    _detail = null;
    cups = null;
    cupsError = null;
    final t = selected;
    final c = t == null ? null : columnOf(t);
    if (c != null) column = c;
    _notify();
    if (id != null) unawaited(_loadDetail());
  }

  /// Reads the selected ticket's lines and, for a cup-by-cup ticket, its cups. A failure leaves the list row and says so.
  Future<void> _loadDetail() async {
    final id = selectedId;
    if (id == null || _disposed) return;
    detailLoading = true;
    cupsError = null;
    _notify();
    try {
      final fresh = await _guard(() => source.detail(id));
      if (_disposed || selectedId != id || fresh == null) return;
      _detail = fresh;
      cups = null;
      if (fresh.ticket.mode == 'CupV1') {
        try {
          cups = await _guard<MainCupSnapshot?>(() => source.cups(fresh));
        } catch (_) {
          cupsError =
              'Chưa tải được trạng thái từng ly. Không cập nhật theo toàn đơn.';
        }
      }
    } on KdsConflict {
      // The ticket is gone from the queue (finished or cancelled elsewhere): the next read of the list drops it.
      _detail = null;
    } catch (_) {
      if (selectedId == id) {
        problem = 'Chưa tải được chi tiết phiếu. Tải lại trước khi thao tác.';
      }
    } finally {
      if (selectedId == id) detailLoading = false;
      _notify();
    }
  }

  void showColumn(KdsColumn next) {
    column = next;
    _notify();
  }

  void filterTable(String? table) {
    tableFilter = table;
    _notify();
  }

  void dismissNotice() {
    notice = null;
    problem = null;
    _notify();
  }

  bool get _free =>
      !busy && !loading && error == null && uncertain == null && !detailLoading;

  bool _commandable(KdsTicket? t) =>
      t != null && !t.ticket.cancellationPending && t.ticket.hold == null;

  bool get canAccept {
    final t = selected;
    return _free && _commandable(t) && columnOf(t!) == KdsColumn.waiting;
  }

  bool get canFinish {
    final t = selected;
    return _free &&
        _commandable(t) &&
        columnOf(t!) == KdsColumn.brewing &&
        t.ticket.mode == 'WholeOrder';
  }

  /// A cup command needs the ticket accepted, no hold, and the Backend's own eligibility for the Bar.
  bool get canCup {
    final t = selected;
    final snapshot = cups;
    return _free &&
        _commandable(t) &&
        t!.ticket.acceptance != null &&
        snapshot != null &&
        snapshot.hold == null &&
        snapshot.eligible;
  }

  Future<void> accept() => _command(
    canAccept,
    'Đã tiếp nhận',
    (t) => source.accept(t, actorName: actorName),
  );

  Future<void> markReady() =>
      _command(canFinish, 'Đã hoàn thành', (t) => source.markReady(t));

  bool get supportsPrinting => source.supportsPrinting;

  /// Labels and reprints need an accepted ticket that is not on hold or under cancellation, and nothing else in flight.
  bool get canPrint {
    final t = selected;
    return _free && _commandable(t) && t!.ticket.acceptance != null;
  }

  /// The Backend prints; this only asks. The notice says so: nothing here confirms that paper came out.
  Future<void> requestLabels(List<JsonObject> selection) => _command(
    canPrint,
    'Đã gửi lệnh in tem (chưa xác nhận giấy đã in) cho',
    (t) => source.requestLabels(t, selection),
  );

  Future<void> reprintSlip(JsonObject job) => _command(
    canPrint && !{'QUEUED', 'PRINTING'}.contains(job['status']),
    'Đã gửi lệnh in lại phiếu (chưa xác nhận giấy đã in) cho',
    (t) => source.reprintSlip(t, job),
  );

  /// The Backend's preview of one print job; null after a failure (the screen says so).
  Future<JsonObject?> previewJob(JsonObject job) async {
    try {
      return await _guard(() => source.preview(job['id'] as String));
    } catch (_) {
      problem = 'Chưa tải được bản xem trước. Thử lại.';
      _notify();
      return null;
    }
  }

  Future<void> cupAction(MainCup cup) {
    final action = cup.preparation == 'Pending' ? 'start' : 'ready';
    return _command(
      canCup && {'Pending', 'Brewing'}.contains(cup.preparation),
      action == 'start' ? 'Đã bắt đầu pha ly của' : 'Đã hoàn thành ly của',
      (t) => source.cupAction(cup, action),
    );
  }

  Future<void> _command(
    bool allowed,
    String doneLabel,
    Future<void> Function(KdsTicket) run,
  ) async {
    final t = selected;
    if (!allowed || t == null) return;
    busy = true;
    notice = null;
    problem = null;
    _notify();
    try {
      await _guard(() => run(t));
      notice = '$doneLabel ${t.ticket.code}.';
    } on KdsConflict catch (e) {
      problem =
          e.message ??
          'Phiếu ${t.ticket.code} đã thay đổi hoặc người khác đã tiếp nhận. Đã tải lại để kiểm tra.';
    } on KdsUncertain catch (e) {
      uncertain = e.toString();
    } on AuthenticationException catch (e) {
      problem = e.message;
    } catch (_) {
      problem =
          'Thao tác chưa hoàn tất. Đã tải lại trạng thái; kiểm tra rồi thử lại.';
    } finally {
      busy = false;
      _notify();
    }
    // After a stale answer, a failure or a success the screen is re-read, so the ticket shows what really happened.
    await load();
  }

  /// Sends the unanswered command again with the very same key and body, or reports that it is still unknown.
  Future<void> retryUncertain() async {
    if (uncertain == null || busy || _disposed) return;
    busy = true;
    problem = null;
    _notify();
    try {
      await _guard(source.retryUncertain);
      uncertain = null;
      notice = 'Đã xác nhận kết quả của yêu cầu trước.';
    } on KdsUncertain catch (e) {
      uncertain = e.toString();
    } on KdsConflict catch (e) {
      uncertain = null;
      problem = e.message ?? 'Phiếu đã thay đổi. Đã tải lại để kiểm tra.';
    } catch (_) {
      uncertain = 'Vẫn chưa xác minh được kết quả. Kiểm tra mạng rồi thử lại.';
    } finally {
      busy = false;
      _notify();
    }
    await load();
  }

  @override
  void dispose() {
    _disposed = true;
    source.dispose();
    super.dispose();
  }
}
