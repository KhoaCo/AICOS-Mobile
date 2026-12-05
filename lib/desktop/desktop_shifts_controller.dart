import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/main_operations.dart';
import '../repositories/main_cashier_shift_repository.dart';
import '../services/main_backend_client.dart';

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

  int get minePageCount =>
      (mineTransactions.length / minePageSize).ceil().clamp(1, 1 << 20);

  List<JsonObject> get minePageRows => mineTransactions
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
        return 'Backend chưa cung cấp hoặc chưa bật tính năng này.';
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
  service('Dịch vụ');

  const NoticeFilter(this.label);
  final String label;

  /// What the Backend calls the kind of a notification, in words. Anything it does not name is a service request.
  static String kindLabel(Object? kind) => switch (kind) {
    'OrderReady' => ready.label,
    'TableBillRequested' => bill.label,
    _ => service.label,
  };

  bool matches(JsonObject item) => switch (this) {
    all => true,
    unread => item['isRead'] != true,
    ready => item['kind'] == 'OrderReady',
    bill => item['kind'] == 'TableBillRequested',
    service => kindLabel(item['kind']) == service.label,
  };
}

/// Notifications of one Vietnamese day, newest first.
class NoticeDay {
  const NoticeDay(this.label, this.items);

  /// "Hôm nay", "Hôm qua" or the date.
  final String label;
  final List<JsonObject> items;
}

/// The staff notifications of the Backend (the 30 newest), read only: marking them read is not offered by the Backend yet.
class DesktopNotificationsController extends ChangeNotifier {
  DesktopNotificationsController({required this.read, this.onExpired});

  final Future<JsonObject> Function() read;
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
  }

  void setFilter(NoticeFilter next) {
    if (filter == next) return;
    filter = next;
    _notify();
  }

  /// How many of the loaded notifications [f] would show.
  int count(NoticeFilter f) => items.where(f.matches).length;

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
      error = null;
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      if (!quiet && !_disposed && generation == _generation) {
        error = e is MainBackendException && {404, 503}.contains(e.statusCode)
            ? 'Backend chưa cung cấp hoặc chưa bật thông báo.'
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
