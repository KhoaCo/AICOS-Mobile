import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/authentication_models.dart';
import '../models/cashier_dashboard_data.dart';
import '../models/main_operations.dart';
import '../models/product_sales.dart';
import '../services/main_backend_client.dart';

/// How a collection was paid, as the report groups it.
enum ReportMethod {
  all('Tất cả'),
  cash('Tiền mặt'),
  qr('QR'),
  other('Khác');

  const ReportMethod(this.label);
  final String label;

  /// The group of one transaction row. Mirrors how [CashierCollections] splits the totals, so a filter never disagrees with them.
  static ReportMethod of(JsonObject row) {
    final method = row['method'];
    if (method == 'Cash') return ReportMethod.cash;
    if ({'QR', 'VietQR', 'Mock'}.contains(method)) return ReportMethod.qr;
    return ReportMethod.other;
  }

  /// How a row says it was paid on screen.
  static String labelOf(JsonObject row) => switch (of(row)) {
    ReportMethod.cash => 'Tiền mặt',
    ReportMethod.qr => 'QR',
    _ => 'Khác',
  };
}

/// The ready-made ranges next to the date picker.
enum ReportPreset {
  today('Hôm nay'),
  last7('7 ngày'),
  last30('30 ngày'),
  thisMonth('Tháng này');

  const ReportPreset(this.label);
  final String label;
}

/// One bar of the chart: an hour (a single day) or a day (a longer range), with what was collected then.
class ReportBucket {
  const ReportBucket(
    this.key,
    this.label,
    this.amount,
    this.count, {
    this.cash = 0,
    this.qr = 0,
  });
  final String key, label;
  final int amount, count;

  /// How much of [amount] was cash and QR; what is left ([other]) was paid some other way.
  final int cash, qr;
  int get other => amount - cash - qr;
}

/// Confirmed collections of the branch over a range of days (at most [maxDays]), read only. The totals come from the Backend for the
/// whole range; the rows are the newest 100, so anything built from rows says so when [partial].
class DesktopReportsController extends ChangeNotifier {
  DesktopReportsController({
    required this.read,
    this.readSales,
    this.onExpired,
    this.compare = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// The longest range, in days, the report accepts (the Backend and the phone app limit it the same way).
  static const maxDays = 93;

  final Future<CashierCollections> Function(CashierPeriod period) read;

  /// Reads what the products sold over a range (from the order list), or null where that is not offered.
  final Future<ProductSales> Function(CashierPeriod period)? readSales;
  final VoidCallback? onExpired;
  final DateTime Function() _clock;

  // Today by the controller's own clock (the same Vietnamese day the presets use).
  late CashierPeriod period = CashierPeriod(today, today);
  ReportMethod method = ReportMethod.all;
  ReportPreset? preset = ReportPreset.today;

  /// What the cashier typed in the transaction search (a reference or an amount).
  String search = '';

  /// The transaction open in the detail of the transaction history.
  String? selectedId;
  CashierCollections? data;

  /// The range just before [period], as long as it, to say how the totals moved; null while it is not read or when it could not be.
  CashierCollections? previous;

  /// What the products sold over [period] (null until read, or when it could not be), and how that read stands. It is separate from
  /// [data]: failing only leaves the products out and never turns the report into an error.
  ProductSales? sales;
  bool salesLoading = false;
  String? salesError;

  /// Whether a read also reads [previousPeriod] and the product sales. Only the report page needs them; the transaction history does not.
  bool compare;
  bool loading = false;
  String? error;

  /// Why the last range the cashier asked for was not used.
  String? rangeMessage;

  int _generation = 0;
  int _salesGeneration = 0;
  bool _disposed = false;

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// Today's date in Vietnam time (a UTC value whose year, month and day are the Vietnamese ones).
  DateTime get today => _clock().toUtc().add(const Duration(hours: 7));

  /// Number of days in the range, both ends included.
  int get days => period.to.difference(period.from).inDays;

  /// The message for a range that cannot be asked for, or null when it can.
  static String? validateRange(DateTime first, DateTime last) {
    final a = DateTime.utc(first.year, first.month, first.day);
    final b = DateTime.utc(last.year, last.month, last.day);
    if (b.isBefore(a)) return 'Ngày kết thúc phải từ ngày bắt đầu trở đi.';
    if (b.difference(a).inDays + 1 > maxDays) {
      return 'Chọn khoảng ngày không quá $maxDays ngày.';
    }
    return null;
  }

  String _failure(Object e) {
    if (e is SessionExpiredException) {
      onExpired?.call();
      return 'Phiên đăng nhập đã hết hạn.';
    }
    if (e is MainBackendException) {
      if ({404, 503}.contains(e.statusCode)) {
        return 'Backend chưa cung cấp hoặc chưa bật báo cáo khoản thu.';
      }
      if (e.statusCode == 403) return 'Tài khoản không đủ quyền xem báo cáo.';
      return e.message;
    }
    if (e is AuthenticationException) return e.message;
    if (e is FormatException) {
      return 'Dữ liệu báo cáo chưa được xác minh nên không hiển thị.';
    }
    return 'Chưa tải được báo cáo. Kiểm tra kết nối và thử lại.';
  }

  /// Uses one of the ready-made ranges and reads it.
  Future<void> usePreset(ReportPreset next) {
    final t = today;
    final first = switch (next) {
      ReportPreset.today => t,
      ReportPreset.last7 => t.subtract(const Duration(days: 6)),
      ReportPreset.last30 => t.subtract(const Duration(days: 29)),
      ReportPreset.thisMonth => DateTime.utc(t.year, t.month, 1),
    };
    return _apply(first, t, next);
  }

  /// Uses the range the cashier picked. False (with [rangeMessage]) when it is not allowed; nothing is read then.
  Future<bool> setRange(DateTime first, DateTime last) async {
    final problem = validateRange(first, last);
    if (problem != null) {
      rangeMessage = problem;
      _notify();
      return false;
    }
    await _apply(first, last, null);
    return true;
  }

  Future<void> _apply(DateTime first, DateTime last, ReportPreset? from) {
    period = CashierPeriod(first, last);
    preset = from;
    rangeMessage = null;
    selectedId = null;
    page = 0;
    data = null;
    previous = null;
    sales = null;
    salesError = null;
    return load();
  }

  void setSearch(String value) {
    if (search == value) return;
    search = value;
    page = 0;
    _notify();
  }

  void select(String? id) {
    selectedId = id;
    _notify();
  }

  void setMethod(ReportMethod next) {
    if (method == next) return;
    method = next;
    page = 0;
    _notify();
  }

  void dismissRangeMessage() {
    rangeMessage = null;
    _notify();
  }

  /// Reads the range again. [quiet] keeps what is on screen if it fails (a refresh in the background).
  Future<void> load({bool quiet = false}) async {
    if (_disposed) return;
    final generation = ++_generation;
    if (!quiet) {
      loading = true;
      error = null;
      _notify();
    }
    try {
      final result = await read(period);
      if (_disposed || generation != _generation) return;
      data = result;
      error = null;
      _notify();
      if (compare) {
        unawaited(loadSales(quiet: quiet));
        await _readPrevious(generation);
      }
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      // A quiet refresh keeps what is on screen when it fails. With nothing on screen there is nothing to keep: a newer quiet read can
      // take the place of the one the cashier started, and a blank page with no reason is worse than an error.
      if ((!quiet || data == null) && !_disposed && generation == _generation) {
        error = _failure(e);
      }
    } finally {
      if (!_disposed && generation == _generation) {
        loading = false;
        _notify();
      }
    }
  }

  /// Reads what the products sold over [period]. [quiet] keeps what is on screen while it reads (and if it fails).
  Future<void> loadSales({bool quiet = false}) async {
    final read = readSales;
    if (read == null || _disposed) return;
    final generation = ++_salesGeneration;
    if (!quiet) {
      salesLoading = true;
      salesError = null;
      _notify();
    }
    try {
      final result = await read(period);
      if (_disposed || generation != _salesGeneration) return;
      sales = result;
      salesError = null;
    } on SessionExpiredException {
      onExpired?.call();
    } catch (e) {
      if (!quiet && !_disposed && generation == _salesGeneration) {
        salesError = e is FormatException
            ? 'Dữ liệu món bán chưa được xác minh nên không hiển thị.'
            : 'Chưa tải được món bán chạy. Kiểm tra kết nối và thử lại.';
      }
    } finally {
      if (!_disposed && generation == _salesGeneration) {
        salesLoading = false;
        _notify();
      }
    }
  }

  /// The days right before [period], as many as it has.
  CashierPeriod get previousPeriod => CashierPeriod(
    period.first.subtract(Duration(days: days)),
    period.first.subtract(const Duration(days: 1)),
  );

  /// Reads [previousPeriod] for the comparison. Failing only leaves the comparison out: it never turns the report into an error.
  Future<void> _readPrevious(int generation) async {
    try {
      final result = await read(previousPeriod);
      if (_disposed || generation != _generation) return;
      previous = result;
    } on SessionExpiredException {
      onExpired?.call();
    } catch (_) {
      if (generation == _generation) previous = null;
    }
  }

  /// How much more (or less) was collected than in [previousPeriod], in whole percent. Null without a comparison, or when nothing was
  /// collected then (there is no base to compare with).
  int? get changePercent {
    final before = previous?.total, now = data?.total;
    if (before == null || now == null || before <= 0) return null;
    return ((now - before) * 100 / before).round();
  }

  /// [part] of the total collected, in whole percent (0 when nothing was collected).
  int percentOf(int part) {
    final total = data?.total ?? 0;
    return total <= 0 ? 0 : (part * 100 / total).round();
  }

  /// What the Backend sent is only the newest 100 transactions of a range that had more.
  bool get partial => data?.hasMore == true;

  /// The transactions of the chosen method, newest first.
  List<JsonObject> get rows {
    final all = data?.rows ?? const <JsonObject>[];
    final shown = [
      for (final row in all)
        if (method == ReportMethod.all || ReportMethod.of(row) == method) row,
    ];
    shown.sort((a, b) => _paidAt(b).compareTo(_paidAt(a)));
    return shown;
  }

  /// [rows] that match the search: the text is found in the reference, or its digits are found in the amount ("50000" and "50.000" both
  /// find 50.000đ).
  List<JsonObject> get searchedRows {
    final text = search.trim().toLowerCase();
    if (text.isEmpty) return rows;
    // Amounts are only searched when the text looks like an amount, so "REF-1" does not find every amount with a 1 in it.
    final looksLikeAmount = RegExp(r'^[\d.,\sđ]+$').hasMatch(text);
    final digits = text.replaceAll(RegExp(r'\D'), '');
    return [
      for (final row in rows)
        if ('${row['reference'] ?? ''}'.toLowerCase().contains(text) ||
            (looksLikeAmount &&
                digits.isNotEmpty &&
                '${row['amount']}'.contains(digits)))
          row,
    ];
  }

  /// The newest [count] transactions the Backend sent, whatever the method filter of the transaction history says.
  List<JsonObject> recent(int count) {
    final all = [...?data?.rows]
      ..sort((a, b) => _paidAt(b).compareTo(_paidAt(a)));
    return all.take(count).toList();
  }

  /// The [count] bars that collected most, the biggest first (the same amount: the earlier one first). Partial when [partial].
  List<ReportBucket> busiest(int count) {
    final all = [...buckets]
      ..sort((a, b) {
        final byAmount = b.amount.compareTo(a.amount);
        return byAmount != 0 ? byAmount : a.key.compareTo(b.key);
      });
    return all.take(count).toList();
  }

  /// The biggest transaction the Backend sent (the newest of equal ones), or null when there is none.
  JsonObject? get largest => _extreme((a, b) => b > a);

  /// The smallest transaction the Backend sent (the newest of equal ones), or null when there is none.
  JsonObject? get smallest => _extreme((a, b) => b < a);

  JsonObject? _extreme(bool Function(int best, int next) better) {
    JsonObject? best;
    for (final row in recent(100)) {
      if (best == null ||
          better(wholeVnd(best['amount']), wholeVnd(row['amount']))) {
        best = row;
      }
    }
    return best;
  }

  /// How many of the transactions the Backend sent were paid the way [m] says (all of them for [ReportMethod.all]).
  int countOf(ReportMethod m) => [
    for (final row in data?.rows ?? const <JsonObject>[])
      if (m == ReportMethod.all || ReportMethod.of(row) == m) row,
  ].length;

  /// The transaction open in the detail, if it is still among the ones shown.
  JsonObject? get selected =>
      searchedRows.where((r) => r['eventId'] == selectedId).firstOrNull;

  /// How many transactions one page of the history shows.
  static const pageSize = 7;

  /// The page of the history on screen (counted from 0). Back to the first one whenever the list changes.
  int page = 0;

  /// How many pages [searchedRows] fills (at least 1).
  int get pageCount {
    final n = searchedRows.length;
    return n == 0 ? 1 : (n + pageSize - 1) ~/ pageSize;
  }

  /// The transactions of the page on screen.
  List<JsonObject> get pageRows {
    final all = searchedRows;
    final at = page.clamp(0, pageCount - 1) * pageSize;
    return all.skip(at).take(pageSize).toList();
  }

  void setPage(int next) {
    final clamped = next.clamp(0, pageCount - 1);
    if (clamped == page) return;
    page = clamped;
    _notify();
  }

  /// The bars of the chart, oldest first: one per hour for a single day, one per day otherwise, each split into cash and QR. Built from
  /// every row the Backend sent (not from the method filter of the transaction history), so it is partial when [partial].
  List<ReportBucket> get buckets {
    final single = days == 1;
    final amounts = <String, int>{}, counts = <String, int>{};
    final cash = <String, int>{}, qr = <String, int>{};
    for (final row in data?.rows ?? const <JsonObject>[]) {
      final local = _paidAt(row).add(const Duration(hours: 7));
      final key = single ? _two(local.hour) : _dayKey(local);
      final amount = wholeVnd(row['amount']);
      amounts[key] = (amounts[key] ?? 0) + amount;
      counts[key] = (counts[key] ?? 0) + 1;
      switch (ReportMethod.of(row)) {
        case ReportMethod.cash:
          cash[key] = (cash[key] ?? 0) + amount;
        case ReportMethod.qr:
          qr[key] = (qr[key] ?? 0) + amount;
        default:
      }
    }
    ReportBucket bucket(String key, String label) => ReportBucket(
      key,
      label,
      amounts[key]!,
      counts[key]!,
      cash: cash[key] ?? 0,
      qr: qr[key] ?? 0,
    );
    if (single) {
      return [
        for (var h = 0; h < 24; h++)
          if (amounts.containsKey(_two(h))) bucket(_two(h), '${_two(h)}h'),
      ];
    }
    final out = <ReportBucket>[];
    for (var i = 0; i < days; i++) {
      final day = period.first.add(Duration(days: i));
      final key = _dayKey(day);
      if (amounts.containsKey(key)) {
        out.add(bucket(key, '${_two(day.day)}/${_two(day.month)}'));
      }
    }
    return out;
  }

  /// The report as a table that opens in a spreadsheet: the totals of the range, then the transactions the Backend sent (the newest 100).
  String toCsv() {
    final d = data;
    if (d == null) return '';
    final lines = <String>[
      'Báo cáo khoản thu đã xác nhận,${period.label}',
      'Tổng thu,${d.total}',
      'Tiền mặt,${d.cash}',
      'QR,${d.qr}',
      if (d.other > 0) 'Khác,${d.other}',
      'Số giao dịch,${d.count}',
      if (d.hasMore)
        'Lưu ý,Danh sách dưới đây chỉ có ${d.rows.length} giao dịch gần nhất',
      '',
      'Thời gian,Mã tham chiếu,Phương thức,Số tiền',
      for (final row in [
        ...d.rows,
      ]..sort((a, b) => _paidAt(b).compareTo(_paidAt(a))))
        [
          _paidAt(row)
              .add(const Duration(hours: 7))
              .toIso8601String()
              .substring(0, 16)
              .replaceFirst('T', ' '),
          _csv('${row['reference'] ?? ''}'),
          ReportMethod.labelOf(row),
          wholeVnd(row['amount']),
        ].join(','),
    ];
    return lines.join('\r\n');
  }

  static String _csv(String v) =>
      v.contains(RegExp(r'[",\r\n]')) ? '"${v.replaceAll('"', '""')}"' : v;

  static DateTime _paidAt(JsonObject row) =>
      DateTime.parse(row['paidAtUtc'] as String).toUtc();
  static String _two(int n) => n.toString().padLeft(2, '0');
  static String _dayKey(DateTime d) =>
      '${d.year}${_two(d.month)}${_two(d.day)}';

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
