import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../repositories/main_cashier_shift_repository.dart';
import '../services/main_backend_client.dart';
import 'desktop_reports_controller.dart' show ReportMethod;

/// The two tabs of the Ca thu ngân page.
enum ShiftsTab {
  current('Ca hiện tại'),
  history('Lịch sử ca');

  const ShiftsTab(this.label);
  final String label;
}

/// Cashier shifts of the branch (history) with the confirmed transactions of one shift. Opening and closing a shift live on the home
/// screen; this controller only reads what the Backend recorded.
class DesktopShiftsController extends ChangeNotifier {
  DesktopShiftsController({required this.repository, this.onExpired});

  final MainCashierShiftRepository repository;
  final VoidCallback? onExpired;

  /// Null = all shifts, else the Backend's status filter ('OPEN' or 'CLOSED').
  String? status;
  List<JsonObject> shifts = const [];

  /// What the cashier typed to find a shift: its code or the name of its cashier.
  String search = '';
  bool loading = false;
  String? error;

  ShiftsTab tab = ShiftsTab.current;

  void setTab(ShiftsTab next) {
    if (tab == next) return;
    tab = next;
    _notify();
  }

  /// The shift the signed-in cashier has open now (set by [followCurrent]) with its confirmed transactions, six to a page on the
  /// "Ca hiện tại" tab. Kept apart from the history's selection.
  static const minePageSize = 6;
  String? mineId;
  List<JsonObject> mineTransactions = const [];
  String? mineError;
  bool mineLoading = false;
  int minePage = 0;
  String? _mineKey;
  int _mineGeneration = 0;

  /// What the cashier typed and chose to narrow the shift's transactions (as on the transaction history): text found in the reference or
  /// the amount, and the payment method. The shift's own figures are never narrowed, only the list.
  String mineSearch = '';
  ReportMethod mineMethod = ReportMethod.all;
  String? mineSelectedId;

  /// [mineTransactions] that match the search and the method.
  List<JsonObject> get mineShown {
    final text = mineSearch.trim().toLowerCase();
    // Amounts are only searched when the text looks like an amount, so "REF-1" does not find every amount with a 1 in it.
    final looksLikeAmount = RegExp(r'^[\d.,\sđ]+$').hasMatch(text);
    final digits = text.replaceAll(RegExp(r'\D'), '');
    return [
      for (final row in mineTransactions)
        if ((mineMethod == ReportMethod.all ||
                ReportMethod.of(row) == mineMethod) &&
            (text.isEmpty ||
                '${row['reference'] ?? ''}'.toLowerCase().contains(text) ||
                (looksLikeAmount &&
                    digits.isNotEmpty &&
                    '${row['amount']}'.contains(digits))))
          row,
    ];
  }

  /// How many transactions of the shift one method holds.
  int mineCountOf(ReportMethod m) => [
    for (final row in mineTransactions)
      if (m == ReportMethod.all || ReportMethod.of(row) == m) row,
  ].length;

  /// The transaction open in the detail, if it is still among the ones the shift has.
  JsonObject? get mineSelected =>
      mineTransactions.where((r) => r['eventId'] == mineSelectedId).firstOrNull;

  void setMineSearch(String value) {
    if (mineSearch == value) return;
    mineSearch = value;
    minePage = 0;
    _notify();
  }

  void setMineMethod(ReportMethod next) {
    if (mineMethod == next) return;
    mineMethod = next;
    minePage = 0;
    _notify();
  }

  void selectMine(String? id) {
    mineSelectedId = id;
    _notify();
  }

  int get minePageCount =>
      (mineShown.length / minePageSize).ceil().clamp(1, 1 << 20);

  List<JsonObject> get minePageRows => mineShown
      .skip(minePage.clamp(0, minePageCount - 1) * minePageSize)
      .take(minePageSize)
      .toList();

  void setMinePage(int next) {
    minePage = next.clamp(0, minePageCount - 1);
    _notify();
  }

  /// Reads the transactions of [shift] (the dashboard's open shift, null when there is none) when it is another shift or its cash
  /// moved since the last read; [force] reads again whatever it says.
  Future<void> followCurrent(JsonObject? shift, {bool force = false}) async {
    if (_disposed) return;
    final id = shift?['id'] as String?;
    final key = id == null
        ? null
        : '$id|${shift!['cashCollected']}|${shift['version']}';
    if (!force && key == _mineKey) return;
    if (id != mineId) {
      mineTransactions = const [];
      minePage = 0;
      mineSearch = '';
      mineMethod = ReportMethod.all;
      mineSelectedId = null;
    }
    mineId = id;
    _mineKey = key;
    mineError = null;
    if (id == null) {
      mineLoading = false;
      _notify();
      return;
    }
    final generation = ++_mineGeneration;
    mineLoading = true;
    _notify();
    try {
      final rows = await repository.transactions(id);
      if (_disposed || generation != _mineGeneration) return;
      mineTransactions = rows;
      minePage = minePage.clamp(0, minePageCount - 1);
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      if (_disposed || generation != _mineGeneration) return;
      // Read again next time: the key must not say it was read.
      _mineKey = null;
      mineError = 'Chưa tải được giao dịch của ca này.';
    } finally {
      if (!_disposed && generation == _mineGeneration) {
        mineLoading = false;
        _notify();
      }
    }
  }

  String? selectedId;
  JsonObject? detail;
  List<JsonObject> transactions = const [];
  String? transactionsError;
  bool detailLoading = false;
  String? detailMessage;

  int _generation = 0;
  int _detailGeneration = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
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
      if (e.statusCode == 403) return 'Tài khoản không đủ quyền xem ca.';
      return e.message;
    }
    if (e is AuthenticationException) return e.message;
    return 'Chưa tải được ca đã xác minh. Kiểm tra kết nối và thử lại.';
  }

  void setSearch(String value) {
    if (search == value) return;
    search = value;
    _notify();
  }

  /// [shifts] that match the search, in the order the Backend sent them (the newest first).
  List<JsonObject> get shown {
    final text = search.trim().toLowerCase();
    if (text.isEmpty) return shifts;
    return [
      for (final row in shifts)
        if ('${row['code']}'.toLowerCase().contains(text) ||
            '${row['cashierName'] ?? ''}'.toLowerCase().contains(text))
          row,
    ];
  }

  void setStatus(String? next) {
    if (status == next) return;
    status = next;
    selectedId = null;
    detail = null;
    transactions = const [];
    _notify();
    unawaited(load());
  }

  Future<void> load({bool quiet = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (!quiet) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final rows = await repository.shifts(status: status);
      if (_disposed || generation != _generation) return;
      shifts = rows;
      error = null;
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

  void select(String? id) {
    selectedId = id;
    detail = null;
    transactions = const [];
    transactionsError = null;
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
      transactions = const [];
      transactionsError = null;
      detailMessage = null;
      _notify();
    }
    try {
      final row = await repository.detail(id);
      List<JsonObject> rows = const [];
      String? rowsError;
      try {
        rows = await repository.transactions(id);
      } on SessionExpiredException {
        rethrow;
      } catch (_) {
        rowsError = 'Chưa tải được giao dịch của ca này.';
      }
      if (_disposed || generation != _detailGeneration) return;
      detail = row;
      transactions = rows;
      transactionsError = rowsError;
      detailMessage = null;
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      if (!quiet && !_disposed && generation == _detailGeneration) {
        detailMessage = e is FormatException
            ? 'Ca chưa được xác minh nên không hiển thị.'
            : _failure(e);
      }
    } finally {
      if (!_disposed && generation == _detailGeneration) {
        detailLoading = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

/// The choices above the notification list: all, the ones not read yet, or one kind.
enum NoticeFilter {
  all('Tất cả'),
  unread('Chưa đọc'),
  ready('Món sẵn sàng'),
  bill('Xin tính tiền'),
  service('Dịch vụ'),
  newOrder('Đơn mới'),
  remake('Làm lại');

  const NoticeFilter(this.label);
  final String label;

  /// The choices a Cashier gets, and the ones a Barista gets (the kinds of notification each role receives).
  static const cashier = [all, unread, ready, bill, service];
  static const barista = [all, unread, newOrder, remake];

  /// What the Backend calls the kind of a notification, in words. Anything it does not name is a service request.
  static String kindLabel(Object? kind) => switch (kind) {
    'OrderReady' => ready.label,
    'TableBillRequested' => bill.label,
    'NewOrder' => newOrder.label,
    'Remake' => remake.label,
    _ => service.label,
  };

  bool matches(JsonObject item) => switch (this) {
    all => true,
    unread => item['isRead'] != true,
    ready => item['kind'] == 'OrderReady',
    bill => item['kind'] == 'TableBillRequested',
    service => kindLabel(item['kind']) == service.label,
    newOrder => item['kind'] == 'NewOrder',
    remake => item['kind'] == 'Remake',
  };
}

/// Which days of notifications the list shows, counted in Vietnamese days (UTC+7).
enum NoticeDayRange {
  all('Mọi ngày'),
  today('Hôm nay'),
  yesterday('Hôm qua'),
  week('7 ngày'),
  picked('Chọn ngày');

  const NoticeDayRange(this.label);
  final String label;
}

/// Notifications of one Vietnamese day, newest first.
class NoticeDay {
  const NoticeDay(this.label, this.items);

  /// "Hôm nay", "Hôm qua" or the date.
  final String label;
  final List<JsonObject> items;
}

/// The staff notifications of the Backend (the newest ones, up to 100). Opening one marks it read for the signed-in person, so its dot goes away and
/// stays away; the Backend remembers it. When the Backend does not answer, the dot comes back and the page says so.
class DesktopNotificationsController extends ChangeNotifier {
  DesktopNotificationsController({
    required this.read,
    this.markRead,
    this.markAllRead,
    this.filters = NoticeFilter.cashier,
    this.onExpired,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  final Future<JsonObject> Function() read;

  /// Tells the Backend one notification (by id) / all of them were read. Null where the Backend does not offer it.
  final Future<void> Function(String id)? markRead;
  final Future<void> Function()? markAllRead;

  /// The choices above the list: the kinds of notification this role receives.
  final List<NoticeFilter> filters;
  final VoidCallback? onExpired;

  List<JsonObject> items = const [];
  NoticeFilter filter = NoticeFilter.all;
  bool loading = false;
  String? error;
  String? selectedId;
  int _generation = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  JsonObject? get selected =>
      items.where((n) => n['id'] == selectedId).firstOrNull;

  void select(String? id) {
    selectedId = id;
    _notify();
    final item = selected;
    final send = markRead;
    if (item != null && item['isRead'] != true && send != null) {
      final itemId = '${item['id']}';
      unawaited(_read({itemId}, () => send(itemId)));
    }
  }

  /// Marks every notification read.
  Future<void> readAll() {
    final send = markAllRead;
    final unread = {
      for (final i in items)
        if (i['isRead'] != true) '${i['id']}',
    };
    return send == null ? Future.value() : _read(unread, send);
  }

  /// True while a mark-read is on its way to the Backend.
  bool marking = false;

  /// The dot goes at once; if the Backend does not take it, the notifications come back as they were and the page says so.
  Future<void> _read(Set<String> ids, Future<void> Function() send) async {
    if (ids.isEmpty || _disposed) return;
    final before = items;
    items = [
      for (final i in items)
        if (ids.contains('${i['id']}')) {...i, 'isRead': true} else i,
    ];
    marking = true;
    _notify();
    try {
      await send();
    } on SessionExpiredException {
      items = before;
      onExpired?.call();
    } catch (_) {
      items = before;
      error =
          'Chưa đánh dấu đã đọc được. Kiểm tra kết nối rồi thử lại, thông báo vẫn ở mục Chưa đọc.';
    } finally {
      marking = false;
      _notify();
    }
  }

  void setFilter(NoticeFilter next) {
    if (filter == next) return;
    filter = next;
    page = 0;
    _notify();
  }

  /// The days the list shows; every day until the person narrows it.
  NoticeDayRange dayRange = NoticeDayRange.all;

  /// The one day [NoticeDayRange.picked] shows (a Vietnamese calendar day).
  DateTime? pickedDay;

  void setDayRange(NoticeDayRange next) {
    if (next == NoticeDayRange.picked) return;
    if (dayRange == next) return;
    dayRange = next;
    page = 0;
    _notify();
  }

  /// Shows the notifications of [day] only.
  void pickDay(DateTime day) {
    dayRange = NoticeDayRange.picked;
    pickedDay = DateTime.utc(day.year, day.month, day.day);
    page = 0;
    _notify();
  }

  static DateTime _vnDay(DateTime t) {
    final vn = t.toUtc().add(const Duration(hours: 7));
    return DateTime.utc(vn.year, vn.month, vn.day);
  }

  /// [item] was created on a day [range] covers. One without a readable time only shows under "Mọi ngày".
  bool inDayRange(JsonObject item, [NoticeDayRange? range]) {
    final r = range ?? dayRange;
    if (r == NoticeDayRange.all) return true;
    final at = DateTime.tryParse('${item['createdAtUtc']}');
    if (at == null) return false;
    final day = _vnDay(at);
    final today = _vnDay(_now());
    return switch (r) {
      NoticeDayRange.all => true,
      NoticeDayRange.today => day == today,
      NoticeDayRange.yesterday =>
        day == today.subtract(const Duration(days: 1)),
      NoticeDayRange.week =>
        !day.isAfter(today) && today.difference(day).inDays < 7,
      NoticeDayRange.picked => pickedDay != null && day == pickedDay,
    };
  }

  /// How many loaded notifications [range] covers (with the chosen kind).
  int countDay(NoticeDayRange range) =>
      items.where((i) => filter.matches(i) && inDayRange(i, range)).length;

  /// Some loaded notification is still unread, whatever is on screen.
  bool get hasUnread => items.any((i) => i['isRead'] != true);

  /// What the cashier typed to find a notification: found in its title or its text.
  String search = '';

  void setSearch(String value) {
    if (search == value) return;
    search = value;
    page = 0;
    _notify();
  }

  /// How many notifications one page of the list shows.
  static const pageSize = 6;

  /// The page of the list on screen (counted from 0). Back to the first one whenever the list is narrowed.
  int page = 0;

  /// The notifications of the chosen filter that match the search, the newest first.
  List<JsonObject> get shown {
    final text = search.trim().toLowerCase();
    DateTime when(JsonObject i) =>
        DateTime.tryParse('${i['createdAtUtc']}') ??
        DateTime.fromMillisecondsSinceEpoch(0);
    return [
      for (final i in items)
        if (filter.matches(i) &&
            inDayRange(i) &&
            (text.isEmpty ||
                '${i['title'] ?? ''}'.toLowerCase().contains(text) ||
                '${i['body'] ?? ''}'.toLowerCase().contains(text)))
          i,
    ]..sort((a, b) => when(b).compareTo(when(a)));
  }

  /// How many pages [shown] fills (at least 1).
  int get pageCount => (shown.length / pageSize).ceil().clamp(1, 1 << 20);

  /// The notifications of the page on screen.
  List<JsonObject> get pageRows => shown
      .skip(page.clamp(0, pageCount - 1) * pageSize)
      .take(pageSize)
      .toList();

  void setPage(int next) {
    final clamped = next.clamp(0, pageCount - 1);
    if (clamped == page) return;
    page = clamped;
    _notify();
  }

  /// How many of the loaded notifications of the chosen days [f] would show.
  int count(NoticeFilter f) =>
      items.where((i) => f.matches(i) && inDayRange(i)).length;

  /// The notifications of the chosen filter grouped by Vietnamese day, the newest day and the newest notification first.
  List<NoticeDay> days(DateTime now) {
    DateTime vn(DateTime t) => t.toUtc().add(const Duration(hours: 7));
    DateTime day(DateTime t) => DateTime.utc(t.year, t.month, t.day);
    final today = day(vn(now));
    DateTime? when(JsonObject i) => DateTime.tryParse('${i['createdAtUtc']}');
    final shown =
        [
          for (final i in items)
            if (filter.matches(i)) i,
        ]..sort(
          (a, b) => (when(b) ?? DateTime(0)).compareTo(when(a) ?? DateTime(0)),
        );
    final groups = <DateTime?, List<JsonObject>>{};
    for (final i in shown) {
      final t = when(i);
      groups.putIfAbsent(t == null ? null : day(vn(t)), () => []).add(i);
    }
    String label(DateTime? d) {
      if (d == null) return 'Chưa rõ ngày';
      final gap = today.difference(d).inDays;
      if (gap == 0) return 'Hôm nay';
      if (gap == 1) return 'Hôm qua';
      return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
    }

    return [for (final e in groups.entries) NoticeDay(label(e.key), e.value)];
  }

  Future<void> load({bool quiet = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (!quiet) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final data = await read();
      if (_disposed || generation != _generation) return;
      items = jsonObjects(data['items'] ?? []);
      page = page.clamp(0, pageCount - 1);
      error = null;
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      if (!quiet && !_disposed && generation == _generation) {
        error = e is MainBackendException && {404, 503}.contains(e.statusCode)
            ? 'Hệ thống chưa cung cấp hoặc chưa bật thông báo.'
            : 'Chưa tải được thông báo. Kiểm tra kết nối và thử lại.';
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
