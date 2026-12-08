import 'package:aicos_mobile/desktop/desktop_reports_controller.dart';
import 'package:aicos_mobile/models/cashier_dashboard_data.dart';
import 'package:flutter_test/flutter_test.dart';

// A pickup order paid on payOS is recorded as "PayOS" and a table bill as "QR". The Backend counts both as QR, so the app must too: with
// the old rule the totals and the rows disagreed ("Cơ cấu phương thức chưa khớp chi tiết") and the PayOS money showed under "Khác".

void main() {
  // The Vietnamese day 7 December 2026.
  final period = CashierPeriod(
    DateTime.utc(2026, 12, 7),
    DateTime.utc(2026, 12, 7),
  );
  final from = period.from, to = period.to;

  Map<String, dynamic> row(String id, String method, int amount) => {
    'eventId': id,
    'branchId': 'b1',
    'method': method,
    'amount': amount,
    'reference': 'R-$id',
    'paidAtUtc': '2026-12-07T04:00:00Z',
  };

  Map<String, dynamic> report(
    List<Map<String, dynamic>> rows,
    int cash,
    int qr,
    int other,
  ) => {
    'branchId': 'b1',
    'from': from.toIso8601String(),
    'to': to.toIso8601String(),
    'metric': 'CONFIRMED_COLLECTIONS_NOT_NET_SALES',
    'confirmedCollected': cash + qr + other,
    'cashCollected': cash,
    'qrCollected': qr,
    'otherCollected': other,
    'transactions': rows.length,
    'hasMore': false,
    'rows': rows,
  };

  test('payOS money is QR, and the totals agree with the rows', () {
    final data = CashierCollections.fromJson(
      report(
        [
          row('1', 'Cash', 100000),
          row('2', 'PayOS', 35000),
          row('3', 'QR', 20000),
          row('4', 'Transfer', 7000),
        ],
        100000,
        55000,
        7000,
      ),
      'b1',
      period,
    );
    expect(data.qr, 55000);
    expect(data.other, 7000);
    expect(ReportMethod.of(row('2', 'PayOS', 1)), ReportMethod.qr);
    expect(ReportMethod.of(row('4', 'Transfer', 1)), ReportMethod.other);
    expect(ReportMethod.of(row('1', 'Cash', 1)), ReportMethod.cash);
  });
}
