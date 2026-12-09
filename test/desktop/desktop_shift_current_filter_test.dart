import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'cashier_api_fake.dart';
import 'desktop_shifts_notifications_test.dart' show openTab, withShifts;

Map<String, dynamic> _tx(
  int i, {
  required String method,
  required int amount,
  String? billId,
}) => {
  'reference': 'REF-$i',
  'eventId': 'ev-$i',
  'method': method,
  'paidAtUtc': DateTime.now().toUtc().toIso8601String(),
  'amount': amount,
  'cashierId': 'user-id',
  'shiftId': 'shift-1',
  'billId': ?billId,
};

Future<void> _open(WidgetTester tester) async {
  final api = withShifts();
  api.shiftTransactions['shift-1'] = [
    _tx(0, method: 'Cash', amount: 10000, billId: 'bill-s1'),
    _tx(1, method: 'QR', amount: 20000),
    _tx(2, method: 'Cash', amount: 30000),
    _tx(3, method: 'PayOS', amount: 40000),
  ];
  await pumpCashier(tester, api: api, size: const Size(1600, 1000));
  await openTab(tester, 'shifts');
}

void main() {
  group('the transactions of the current shift', () {
    testWidgets('the methods narrow the list and say how many each holds', (
      tester,
    ) async {
      await _open(tester);
      expect(find.text('Tất cả (4)'), findsOneWidget);
      expect(find.text('Tiền mặt (2)'), findsOneWidget);
      // PayOS counts as QR, as in the report.
      expect(find.text('QR (2)'), findsOneWidget);
      expect(find.byKey(const Key('shiftcur-method-other')), findsNothing);
      await tester.tap(find.byKey(const Key('shiftcur-method-qr')));
      await tester.pumpAndSettle();
      expect(find.text('Hiển thị 1–2 / 2 giao dịch'), findsOneWidget);
      expect(find.byKey(const Key('shiftcur-row-ev-1')), findsOneWidget);
      expect(find.byKey(const Key('shiftcur-row-ev-3')), findsOneWidget);
      expect(find.byKey(const Key('shiftcur-row-ev-0')), findsNothing);
      await tester.tap(find.byKey(const Key('shiftcur-method-all')));
      await tester.pumpAndSettle();
      expect(find.text('Hiển thị 1–4 / 4 giao dịch'), findsOneWidget);
    });

    testWidgets('the search finds a reference or an amount, and clears', (
      tester,
    ) async {
      await _open(tester);
      await tester.enterText(find.byKey(const Key('shiftcur-search')), 'REF-2');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-row-ev-2')), findsOneWidget);
      expect(find.byKey(const Key('shiftcur-row-ev-0')), findsNothing);
      await tester.enterText(
        find.byKey(const Key('shiftcur-search')),
        '40.000',
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-row-ev-3')), findsOneWidget);
      expect(find.text('Hiển thị 1–1 / 4 giao dịch'), findsNothing);
      await tester.enterText(find.byKey(const Key('shiftcur-search')), 'zzz');
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-no-match')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shiftcur-search-clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-no-match')), findsNothing);
      expect(find.text('Hiển thị 1–4 / 4 giao dịch'), findsOneWidget);
    });

    testWidgets('a row opens the transaction with its shift and cashier', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(find.byKey(const Key('shiftcur-row-ev-0')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-detail-dialog')), findsOneWidget);
      expect(find.byKey(const Key('tx-detail')), findsOneWidget);
      expect(
        tester
            .widget<SelectableText>(find.byKey(const Key('tx-detail-ref')))
            .data,
        'REF-0',
      );
      expect(
        tester.widget<SelectableText>(find.byKey(const Key('tx-shift'))).data,
        'CA-TEST',
      );
      expect(
        tester.widget<SelectableText>(find.byKey(const Key('tx-cashier'))).data,
        'Thu ngân thử nghiệm',
      );
      // A collection for a bill can go to the invoice; closing leaves the list as it was.
      expect(find.byKey(const Key('tx-open-orders')), findsOneWidget);
      await tester.tap(find.byKey(const Key('shiftcur-detail-close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-detail-dialog')), findsNothing);
      expect(find.text('Hiển thị 1–4 / 4 giao dịch'), findsOneWidget);
    });

    testWidgets('"Xem hóa đơn" closes the detail and opens the invoices page', (
      tester,
    ) async {
      await _open(tester);
      await tester.tap(find.byKey(const Key('shiftcur-row-ev-0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tx-open-orders')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('shiftcur-detail-dialog')), findsNothing);
      expect(find.byKey(const Key('shiftcur-titles')), findsNothing);
    });
  });
}
