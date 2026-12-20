import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import 'kds_source.dart';
import 'main_kds_history_source.dart';

/// Which finished tickets the history page lists.
enum KdsHistoryScope {
  mine('Của tôi'),
  all('Cả quầy'),
  cancelled('Đã hủy');

  const KdsHistoryScope(this.label);
  final String label;
}

/// Which day of the bar the history page shows. The bar's day starts at [DesktopKdsHistoryController.dayStartsAtHour] in the morning, so
/// an order made at 1 a.m. still belongs to the evening before.
enum KdsHistoryDay {
  all('Mọi ngày'),
  today('Hôm nay'),
  yesterday('Hôm qua'),
  week('7 ngày'),
  picked('Chọn ngày');

  const KdsHistoryDay(this.label);
  final String label;
}

/// The history page of the Barista workspace: the tickets the bar has finished (made, served or cancelled), newest first, narrowed to the
/// ones this barista accepted, to the cancelled ones or left whole, and found by order code or table. Read only. The state lives above
/// the layout, so a resize keeps the choice, the search and the selected ticket.
class DesktopKdsHistoryController extends ChangeNotifier {
  DesktopKdsHistoryController({
    required this.source,
    required this.actorName,
    this.actorId,
    this.onExpired,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final DateTime Function() _now;

  /// The hour the bar's day starts (the same as on the ticket board).
  static const dayStartsAtHour = 4;

  final KdsHistorySource source;
  final String actorName;
  final String? actorId;

  /// The sign-in ended: the app goes back to the sign-in screen.
  final VoidCallback? onExpired;

  List<KdsTicket> tickets = const [];
  KdsHistoryScope scope = KdsHistoryScope.mine;
  KdsHistoryDay day = KdsHistoryDay.all;

  /// The date chosen with [KdsHistoryDay.picked] (only its year, month and day count).
  DateTime? pickedDate;
  String search = '';
  bool loading = false;
  bool loaded = false;
  String? error;
  String? selectedId;
  KdsTicket? _detail;
  bool detailLoading = false;
  String? detailError;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  bool get hasMore => source.hasMore;

  bool _inScope(KdsHistoryScope s, KdsTicket t) => switch (s) {
    KdsHistoryScope.mine => t.acceptedBy(id: actorId, name: actorName),
    KdsHistoryScope.all => true,
    KdsHistoryScope.cancelled => t.ticket.status == 'Cancelled',
  };

  DateTime get _todayStart {
    final now = _now();
    final start = DateTime(now.year, now.month, now.day, dayStartsAtHour);
    return now.isBefore(start)
        ? start.subtract(const Duration(days: 1))
        : start;
  }

  /// The day [d] as a half open range [from, to); null when it has no bound ([KdsHistoryDay.all], or a day not chosen yet).
  (DateTime, DateTime)? _range(KdsHistoryDay d) {
    final today = _todayStart;
    final tomorrow = today.add(const Duration(days: 1));
    switch (d) {
      case KdsHistoryDay.all:
        return null;
      case KdsHistoryDay.today:
        return (today, tomorrow);
      case KdsHistoryDay.yesterday:
        return (today.subtract(const Duration(days: 1)), today);
      case KdsHistoryDay.week:
        return (today.subtract(const Duration(days: 6)), tomorrow);
      case KdsHistoryDay.picked:
        final p = pickedDate;
        if (p == null) return null;
        final from = DateTime(p.year, p.month, p.day, dayStartsAtHour);
        return (from, from.add(const Duration(days: 1)));
    }
  }

  /// The ticket was made inside day [d]. One without a creation time cannot be placed, so it is always shown.
  bool _dayMatches(KdsTicket t, KdsHistoryDay d) {
    final created = t.createdAt;
    final range = _range(d);
    if (created == null || range == null) return true;
    return !created.isBefore(range.$1) && created.isBefore(range.$2);
  }

  bool _found(KdsTicket t) {
    final text = search.trim().toLowerCase();
    return text.isEmpty ||
        t.ticket.code.toLowerCase().contains(text) ||
        t.ticket.location.toLowerCase().contains(text);
  }

  /// How many loaded tickets [s] would show with the search as it is.
  int count(KdsHistoryScope s) => tickets
      .where((t) => _inScope(s, t) && _found(t) && _dayMatches(t, day))
      .length;

  /// How many loaded tickets fall in day [d], whatever the scope and the search are.
  int countDay(KdsHistoryDay d) =>
      tickets.where((t) => _dayMatches(t, d)).length;

  /// The tickets of the chosen scope that match the search, the newest first.
  List<KdsTicket> get shown =>
      [
        for (final t in tickets)
          if (_inScope(scope, t) && _found(t) && _dayMatches(t, day)) t,
      ]..sort(
        (a, b) =>
            (b.createdAt ?? DateTime(0)).compareTo(a.createdAt ?? DateTime(0)),
      );

  /// The selected ticket: the fresh read when there is one, else the row of the list.
  KdsTicket? get selected {
    final row = tickets.where((t) => t.id == selectedId).firstOrNull;
    if (row == null) return null;
    final detail = _detail;
    return detail != null && detail.id == selectedId ? detail : row;
  }

  void setScope(KdsHistoryScope next) {
    if (scope == next) return;
    scope = next;
    _notify();
  }

  void setDay(KdsHistoryDay next) {
    if (day == next) return;
    day = next;
    _notify();
  }

  /// Shows the one day [date] (a day picked in the calendar).
  void pickDate(DateTime date) {
    pickedDate = DateTime(date.year, date.month, date.day);
    day = KdsHistoryDay.picked;
    _notify();
  }

  void setSearch(String value) {
    if (search == value) return;
    search = value;
    _notify();
  }

  Future<T?> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on SessionExpiredException {
      onExpired?.call();
      return null;
    }
  }

  /// Reads the first page again. A [quiet] read (the page was shown before) keeps what is on screen if it fails.
  Future<void> load({bool quiet = false}) async {
    if (loading || _disposed) return;
    loading = true;
    if (!quiet) error = null;
    _notify();
    try {
      final next = await _guard(source.fetch);
      if (_disposed || next == null) return;
      tickets = next;
      loaded = true;
      error = null;
      if (tickets.every((t) => t.id != selectedId)) _clearSelection();
    } catch (_) {
      if (!quiet || !loaded) {
        error = 'Không tải được lịch sử phiếu. Kiểm tra kết nối rồi thử lại.';
      }
    } finally {
      loading = false;
      _notify();
    }
  }

  /// Adds the next page to the list.
  Future<void> loadMore() async {
    if (loading || !hasMore || _disposed) return;
    loading = true;
    _notify();
    try {
      final next = await _guard(source.fetchMore);
      if (_disposed || next == null) return;
      tickets = next;
    } catch (_) {
      error = 'Không tải thêm được phiếu. Kiểm tra kết nối rồi thử lại.';
    } finally {
      loading = false;
      _notify();
    }
  }

  void _clearSelection() {
    selectedId = null;
    _detail = null;
    detailError = null;
  }

  /// Selects a ticket and reads its lines; selecting null (the narrow window's back button) clears the choice.
  Future<void> select(String? id) async {
    if (id == null) {
      _clearSelection();
      _notify();
      return;
    }
    selectedId = id;
    _detail = null;
    detailError = null;
    detailLoading = true;
    _notify();
    try {
      final fresh = await _guard(() => source.detail(id));
      if (_disposed || selectedId != id) return;
      _detail = fresh;
    } catch (_) {
      if (selectedId == id) {
        detailError = 'Chưa đọc được các món của phiếu này.';
      }
    } finally {
      if (selectedId == id) detailLoading = false;
      _notify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    source.dispose();
    super.dispose();
  }
}
