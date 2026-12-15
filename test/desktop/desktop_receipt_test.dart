import 'package:aicos_mobile/desktop/receipts/desktop_receipt_printer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'cashier_api_fake.dart';

class RecordingPrinter implements DesktopReceiptPrinter {
  RecordingPrinter(this.outcome);
  final PrintOutcome outcome;
  final jobs = <String>[];

  @override
  String get name => 'Máy in thử';

  @override
  Future<PrintOutcome> printHtml(String html) async {
    jobs.add(html);
    return outcome;
  }
}

/// Records what the app puts on the clipboard.
List<String> captureClipboard(WidgetTester tester) {
  final copied = <String>[];
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
    SystemChannels.platform,
    (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add((call.arguments as Map)['text'] as String);
      }
      return null;
    },
  );
  addTearDown(
    () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      null,
    ),
  );
  return copied;
}

Future<void> openTable(WidgetTester tester, String code) async {
  await tester.ensureVisible(find.byKey(const Key('cashier-tab-tables')));
  await tester.pump();
  await tester.tap(find.byKey(const Key('cashier-tab-tables')));
  await settle(tester);
  await tapTable(tester, Key('cashier-table-$code'));
  await settle(tester);
}

Future<void> openReceipt(WidgetTester tester) async {
  // One button for both: the preview says whether it is the estimate or the invoice.
  final b = find.byKey(const Key('cashier-receipt'));
  await tester.ensureVisible(b);
  await tester.pump();
  await tester.tap(b);
  await settle(tester);
  await tester.pumpAndSettle();
}

Future<void> tapDialog(WidgetTester tester, String key) async {
  await tester.tap(find.byKey(Key(key)));
  await settle(tester);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an estimate can be previewed on a default build, read-only', (
    tester,
  ) async {
    final (api, _) = await pumpCashier(tester);
    await openTable(tester, 'S01');
    expect(find.text('In bill'), findsOneWidget);
    expect(find.text('In tạm tính'), findsNothing);
    await openReceipt(tester);
    expect(find.text('Xem trước bill'), findsOneWidget);
    // The slip is a plain "BILL"; being unpaid it says so in its status, not in its title.
    expect(find.text('BILL'), findsWidgets);
    expect(find.textContaining('PHIẾU TẠM TÍNH'), findsNothing);
    expect(find.textContaining('CHƯA THANH TOÁN'), findsWidgets);
    expect(find.text('Phin Sữa Đá'), findsWidgets);
    expect(find.textContaining('90.000'), findsWidgets);
    expect(api.writes, isEmpty);
    expect(api.invoiceReads, isEmpty, reason: 'an unpaid bill has no invoice');
  });

  testWidgets(
    'with no live QR the estimate carries the branch\'s fixed QR, once',
    (tester) async {
      await pumpCashier(tester);
      await openTable(tester, 'S01');
      await openReceipt(tester);
      expect(find.byType(QrImageView), findsOneWidget);
    },
  );

  testWidgets(
    'with a live bank QR the slip carries that QR and not the fixed one',
    (tester) async {
      final api = CashierApi()..qrState = 'PENDING';
      await pumpCashier(tester, api: api);
      await openTable(tester, 'S01');
      await openReceipt(tester);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(
        api.reads.where((r) => r.contains('transfer-qr')),
        isEmpty,
        reason: 'the fixed QR is not even asked for when a live QR exists',
      );
    },
  );

  testWidgets(
    'copying puts the K80 HTML on the clipboard, prints nothing, changes nothing',
    (tester) async {
      final copied = captureClipboard(tester);
      final printer = RecordingPrinter(PrintOutcome.handedOff);
      final (api, _) = await pumpCashier(tester, receiptPrinter: printer);
      await openTable(tester, 'S01');
      await openReceipt(tester);
      await tapDialog(tester, 'receipt-copy');
      expect(copied, hasLength(1));
      expect(copied.single, contains('Phin Sữa Đá'));
      expect(copied.single, contains('<html'));
      expect(find.textContaining('Chưa gửi máy in'), findsOneWidget);
      expect(printer.jobs, isEmpty);
      expect(api.writes, isEmpty);
    },
  );

  testWidgets('a hand-off to a printer is never reported as "printed"', (
    tester,
  ) async {
    final printer = RecordingPrinter(PrintOutcome.handedOff);
    final (api, _) = await pumpCashier(tester, receiptPrinter: printer);
    await openTable(tester, 'S01');
    await openReceipt(tester);
    await tapDialog(tester, 'receipt-print');
    expect(printer.jobs, hasLength(1));
    expect(printer.jobs.single, contains('Phin Sữa Đá'));
    expect(find.textContaining('Chưa xác nhận giấy đã in'), findsOneWidget);
    expect(find.textContaining('Đã in'), findsNothing);
    expect(api.writes, isEmpty, reason: 'printing never touches the bill');
  });

  testWidgets(
    'a paid bill opens the invoice built from the hệ thống\'s payment proof',
    (tester) async {
      final api = CashierApi()
        ..s1Paid = true
        ..s1Method = 'Cash'
        ..s1Tendered = 100000;
      await pumpCashier(tester, api: api);
      await openTable(tester, 'S01');
      expect(find.text('In bill'), findsOneWidget);
      await openReceipt(tester);
      expect(find.text('Xem trước bill'), findsOneWidget);
      expect(api.invoiceReads, hasLength(1));
      expect(find.textContaining('Tiền mặt'), findsWidgets);
      expect(api.writes, isEmpty);
    },
  );

  testWidgets(
    'copying re-reads the bill first, so a changed bill is what gets copied',
    (tester) async {
      final copied = captureClipboard(tester);
      final (api, _) = await pumpCashier(tester);
      await openTable(tester, 'S01');
      await openReceipt(tester);
      final reads = api.reads
          .where((r) => r.contains('/payments/bills?'))
          .length;
      await tapDialog(tester, 'receipt-copy');
      expect(
        api.reads.where((r) => r.contains('/payments/bills?')).length,
        greaterThan(reads),
      );
      expect(copied, hasLength(1));
    },
  );

  testWidgets('an invoice that cannot be read shows the error with retry', (
    tester,
  ) async {
    final api = CashierApi()
      ..s1Paid = true
      ..s1Method = 'Cash'
      ..s1Tendered = 100000
      ..invoiceFails = true;
    await pumpCashier(tester, api: api);
    await openTable(tester, 'S01');
    await openReceipt(tester);
    expect(find.byKey(const Key('receipt-error')), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.byKey(const Key('receipt-print')))
          .onPressed,
      isNull,
    );
    api.invoiceFails = false;
    await tester.tap(find.text('Thử lại'));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('receipt-error')), findsNothing);
    expect(find.text('Xem trước bill'), findsOneWidget);
  });

  testWidgets('a table with no session has no receipt button', (tester) async {
    await pumpCashier(tester);
    await openTable(tester, 'S03');
    expect(find.byKey(const Key('cashier-receipt')), findsNothing);
  });

  for (final entry in {
    '640x480': const Size(640, 480),
    '1024x768': const Size(1024, 768),
    '1366x768': const Size(1366, 768),
  }.entries) {
    testWidgets('the receipt preview fits at ${entry.key} @1.6x', (
      tester,
    ) async {
      await pumpCashier(tester, size: entry.value, textScale: 1.6);
      await openTable(tester, 'S01');
      await openReceipt(tester);
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('receipt-close')), findsOneWidget);
      final close = tester.getRect(find.byKey(const Key('receipt-close')));
      expect(close.bottom <= entry.value.height + 0.5, isTrue);
    });
  }
}
