import 'main_operations.dart';
import 'session_backend_bill.dart';

/// Branch business dates use Vietnam time, independent of the device timezone.
class CashierPeriod {
  CashierPeriod(DateTime first, DateTime last)
    : from = DateTime.utc(
        first.year,
        first.month,
        first.day,
      ).subtract(const Duration(hours: 7)),
      to = DateTime.utc(
        last.year,
        last.month,
        last.day + 1,
      ).subtract(const Duration(hours: 7));
  factory CashierPeriod.today() {
    final day = DateTime.now().toUtc().add(const Duration(hours: 7));
    return CashierPeriod(day, day);
  }
  final DateTime from, to;
  DateTime get first => from.add(const Duration(hours: 7));
  DateTime get last =>
      to.add(const Duration(hours: 7)).subtract(const Duration(days: 1));
  String get label => '${_date(first)} – ${_date(last)}';
  bool contains(DateTime time) =>
      !time.toUtc().isBefore(from) && time.toUtc().isBefore(to);
  static String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
}

/// Whether a confirmed collection was paid by a code or an online gateway. It must agree with the Backend's `qrCollected`: a pickup order
/// paid on payOS is recorded under the provider's name, a table bill under `QR`.
bool isQrCollection(Object? method) =>
    const {'QR', 'VietQR', 'Mock', 'PayOS', 'Momo', 'ZaloPay'}.contains(method);

class CashierCollections {
  CashierCollections.fromJson(
    JsonObject json,
    String branch,
    CashierPeriod period,
  ) : total = wholeVnd(json['confirmedCollected']),
      cash = wholeVnd(json['cashCollected']),
      qr = wholeVnd(json['qrCollected']),
      other = wholeVnd(json['otherCollected']),
      count = json['transactions'] as int,
      hasMore = json['hasMore'] as bool,
      rows = List.unmodifiable(jsonObjects(json['rows'])) {
    if (json['branchId'] != branch ||
        DateTime.parse(json['from'] as String).toUtc() != period.from ||
        DateTime.parse(json['to'] as String).toUtc() != period.to ||
        json['metric'] != 'CONFIRMED_COLLECTIONS_NOT_NET_SALES' ||
        total != cash + qr + other ||
        count < 0 ||
        rows.length > 100 ||
        rows.length > count ||
        !hasMore && rows.length != count) {
      throw const FormatException('Phạm vi hoặc tổng khoản thu không hợp lệ.');
    }
    final ids = <String>{};
    var visible = 0;
    for (final row in rows) {
      if (row['branchId'] != branch ||
          !ids.add(row['eventId'] as String) ||
          !period.contains(DateTime.parse(row['paidAtUtc'] as String)) ||
          row['status'] != null && row['status'] != 'SUCCEEDED') {
        throw const FormatException(
          'Khoản thu chưa được xác minh hoặc sai phạm vi.',
        );
      }
      final amount = wholeVnd(row['amount']);
      if (amount <= 0) throw const FormatException('Khoản thu phải lớn hơn 0.');
      visible += amount;
    }
    if (visible > total || !hasMore && visible != total) {
      throw const FormatException('Chi tiết khoản thu chưa khớp tổng.');
    }
    if (!hasMore) {
      var rowCash = 0, rowQr = 0, rowOther = 0;
      for (final row in rows) {
        final amount = wholeVnd(row['amount']);
        if (row['method'] == 'Cash') {
          rowCash += amount;
        } else if (isQrCollection(row['method'])) {
          rowQr += amount;
        } else {
          rowOther += amount;
        }
      }
      if (rowCash != cash || rowQr != qr || rowOther != other) {
        throw const FormatException('Cơ cấu phương thức chưa khớp chi tiết.');
      }
    }
  }
  final int total, cash, qr, other, count;
  final bool hasMore;
  final List<JsonObject> rows;
}

class CashierPendingBill {
  CashierPendingBill(this.bill, this.openedAt);
  final SessionBackendBill bill;
  final DateTime openedAt;
  String get location => 'Bàn ${bill.quote['tableCode']}';
  int get quantity => bill.lines.fold(0, (sum, line) => sum + line.quantity);
  String get status => bill.needsReconciliation
      ? 'Cần đối soát'
      : bill.pending
      ? 'Đang chờ QR'
      : 'Chưa thanh toán';
}

class CashierActivity {
  const CashierActivity(
    this.id,
    this.title,
    this.subtitle,
    this.time, {
    this.financial = false,
  });
  final String id, title, subtitle;
  final DateTime time;
  final bool financial;
}
