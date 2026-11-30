import 'dart:async';
import 'package:aicos_mobile/widgets/billing/customer_receipt_paper.dart';
import 'package:aicos_mobile/models/customer_receipt.dart';
import 'package:aicos_mobile/models/session_bill_view.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/models/session_backend_bill.dart';
import 'package:aicos_mobile/services/customer_receipt_printer.dart';
import 'package:aicos_mobile/services/session_paid_invoice_document.dart';
import 'package:aicos_mobile/widgets/aicos_logo.dart';
import 'package:aicos_mobile/widgets/billing/customer_receipt_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'session_bill_backend_integration_test.dart' show backendBill;

CustomerReceipt paidReceipt() => SessionPaidInvoiceDocument(
  SessionBackendBill.fromJson(
    backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED'),
  ),
  cashierName: 'Nguyễn Thị Lan',
  store: const ReceiptStore(
    name: 'AICOS Nguyễn Văn Cừ',
    address: '123 Nguyễn Văn Cừ',
    phone: '1900 1234',
  ),
  printedAt: DateTime(2026, 11, 17, 10, 24),
).receipt;

void main() {
  for (final paid in [false, true]) {
    testWidgets('K80 keeps payment status clear at 320px (paid: $paid)', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(320, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final original = paidReceipt();
      final receipt = CustomerReceipt(
        lines: original.lines,
        amounts: original.amounts,
        printedAt: original.printedAt,
        store: original.store,
        details: original.details,
        paymentDetails: original.paymentDetails,
        paid: paid,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MediaQuery(
              data: const MediaQueryData(textScaler: TextScaler.linear(1.3)),
              child: SingleChildScrollView(
                child: CustomerReceiptPaper(receipt: receipt),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final title = paid
          ? 'HÓA ĐƠN THANH TOÁN'
          : 'PHIẾU TẠM TÍNH – CHƯA THANH TOÁN';
      expect(find.text(title), findsOneWidget);
      expect(receipt.html, contains(title));
      expect(find.text('ĐÃ THANH TOÁN'), paid ? findsOneWidget : findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
  test('K80 uses all quote snapshots, no debt, scripts or invented QR', () {
    final receipt = paidReceipt();
    expect(receipt.lines.length, 4);
    expect(receipt.lines.fold(0, (n, line) => n + line.quantity), 5);
    final html = receipt.html;
    for (final value in [
      'content="80mm"',
      'width:74mm',
      'STT',
      'Đơn giá',
      'Thành tiền',
      '235.000đ',
      'Đường 50%',
      'Đường 70%',
      'Nguyễn Thị Lan',
      '1900 1234',
      'HÓA ĐƠN THANH TOÁN',
      'ĐÃ THANH TOÁN',
    ]) {
      expect(html, contains(value));
    }
    for (final value in [
      'Còn phải thu',
      'qrserver',
      '<script',
      '<svg',
      'Phí dịch vụ',
      'Thuế',
    ]) {
      expect(html, isNot(contains(value)));
    }
    expect(() => receipt.lines.clear(), throwsUnsupportedError);
  });
  test('pending QR cannot print as paid; confirmed QR has no cash tender', () {
    final pending = SessionBackendBill.fromJson(
      backendBill(status: 'UNPAID', paymentStatus: 'PENDING'),
    );
    expect(() => SessionPaidInvoiceDocument(pending), throwsFormatException);
    final json = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
    (json['payment'] as Map)['method'] = 'QR';
    final html = SessionPaidInvoiceDocument(
      SessionBackendBill.fromJson(json),
    ).html;
    expect(html, contains('QR Pay'));
    expect(html, isNot(contains('Tiền khách đưa')));
  });
  test('Cash prints only validated tender/change from Backend', () {
    final json = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
    final payment = json['payment'] as Map;
    payment['amountTendered'] = 250000;
    payment['change'] = 15000;
    final html = SessionPaidInvoiceDocument(
      SessionBackendBill.fromJson(json),
    ).html;
    expect(html, contains('250.000đ'));
    expect(html, contains('15.000đ'));
    payment['change'] = 15001;
    expect(() => SessionBackendBill.fromJson(json), throwsFormatException);
  });
  test(
    'logo HTML accepts only embedded images, not remote/tracking assets',
    () {
      expect(
        () => paidReceipt().toHtml(logoDataUri: 'https://example.com/logo.png'),
        throwsFormatException,
      );
      expect(
        paidReceipt().toHtml(logoDataUri: 'data:image/png;base64,aGVsbG8='),
        contains('<img'),
      );
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('K80 preview and new logo fit $width with long topping names', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final original = paidReceipt();
      final data = CustomerReceipt(
        lines: List.generate(
          35,
          (i) => const OrderItem(
            name:
                'Cà phê sữa đá đặc biệt kèm nhiều loại topping theo yêu cầu của khách',
            options:
                'Size L · Đường 50% · Ít đá · Trân châu trắng · Thạch cà phê · Kem sữa · Hạt điều · Thêm espresso',
            note:
                'Đóng nắp riêng, không dùng ống hút và phục vụ cùng bánh mì nóng',
            quantity: 1,
            unitPrice: 45000,
            status: OrderItemStatus.served,
          ),
        ),
        amounts: const SessionBillAmounts(subtotal: 1575000, total: 1575000),
        printedAt: original.printedAt,
        details: original.details,
        store: original.store,
        paymentDetails: original.paymentDetails,
        paid: true,
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomerReceiptPreview(loadReceipt: () async => data),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(AicosLogo), findsOneWidget);
      expect(find.text('In hóa đơn'), findsOneWidget);
      expect(find.text('Còn phải thu'), findsNothing);
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -10000),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hẹn gặp lại tại AICOS Coffee.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  testWidgets(
    'print/reprint revalidates, single-flight and never claims physical success',
    (tester) async {
      var loads = 0, calls = 0;
      String? printed;
      final pending = Completer<String>();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        CustomerReceiptPrinter.channel,
        (call) async {
          calls++;
          printed = (call.arguments as Map)['html'] as String;
          return calls == 1 ? pending.future : 'dialog_opened';
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          CustomerReceiptPrinter.channel,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomerReceiptPreview(
              loadReceipt: () async {
                loads++;
                return paidReceipt();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('In hóa đơn'));
      await tester.pump();
      await tester.tap(find.text('In hóa đơn'));
      await tester.pump();
      expect(calls, 1);
      expect(loads, 2);
      pending.complete('dialog_opened');
      await tester.pumpAndSettle();
      expect(printed, contains('data:image/jpeg;base64,'));
      expect(printed, isNot(contains('Còn phải thu')));
      await tester.ensureVisible(find.textContaining('Chưa xác nhận đã in'));
      expect(find.textContaining('Chưa xác nhận đã in'), findsOneWidget);
      await tester.tap(find.text('In hóa đơn'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(loads, 3);
    },
  );
  testWidgets(
    'printer error supports retry; failed Backend revalidation never prints',
    (tester) async {
      var calls = 0;
      var allowed = true;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        CustomerReceiptPrinter.channel,
        (call) async {
          calls++;
          throw PlatformException(code: 'printer_offline');
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          CustomerReceiptPrinter.channel,
          null,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomerReceiptPreview(
              loadReceipt: () async {
                if (!allowed) throw const FormatException('unverified');
                return paidReceipt();
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('In hóa đơn'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.byType(CustomerReceiptPaper), findsOneWidget);
      allowed = false;
      await tester.tap(find.text('In hóa đơn'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.byType(CustomerReceiptPaper), findsNothing);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, 'In hóa đơn'),
            )
            .onPressed,
        isNull,
      );
      expect(find.text('Thử lại'), findsOneWidget);
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.byType(CustomerReceiptPaper), findsNothing);
      expect(calls, 1);
      allowed = true;
      await tester.tap(find.text('Thử lại'));
      await tester.pumpAndSettle();
      expect(find.byType(CustomerReceiptPaper), findsOneWidget);
      await tester.tap(find.text('In hóa đơn'));
      await tester.pumpAndSettle();
      expect(calls, 2);
      expect(tester.takeException(), isNull);
    },
  );
}
