import 'dart:io';
import 'package:aicos_mobile/models/customer_receipt.dart';
import 'package:aicos_mobile/models/session_bill_view.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/utils/display_formatters.dart';
import 'package:aicos_mobile/widgets/billing/customer_receipt_paper.dart';
import 'package:aicos_mobile/widgets/billing/customer_receipt_preview.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'payos_bank_qr_test.dart' show buildQr, flip;

CustomerReceipt slip({
  String? qr,
  bool paid = false,
  int total = 235000,
  DateTime? expires,
}) => CustomerReceipt(
  lines: const [
    OrderItem(
      name: 'Cà phê sữa đá',
      options: 'Size L · Đường 50%',
      quantity: 2,
      unitPrice: 45000,
      status: OrderItemStatus.served,
    ),
    OrderItem(
      name: 'Bánh mì trứng',
      options: '',
      quantity: 1,
      unitPrice: 25000,
      status: OrderItemStatus.served,
    ),
  ],
  amounts: SessionBillAmounts(subtotal: 115000, total: total),
  printedAt: DateTime(2026, 11, 25, 10, 24),
  details: const {'Bàn': 'A05', 'Phiên': '4aa6882f'},
  store: const ReceiptStore(
    name: 'AICOS Nguyễn Huệ',
    address: '123 Nguyễn Huệ, Q.1',
    phone: '1900 1234',
  ),
  paid: paid,
  bankQrPayload: qr,
  qrExpiresAt: expires,
);

void main() {
  test('unpaid slip prints an embedded SVG QR for a valid bank QR only', () {
    final qr = buildQr(115000);
    final good = slip(qr: qr, total: 115000);
    expect(good.bankQr, qr);
    expect(good.html, contains('<svg'));
    expect(good.html, contains('QUÉT MÃ ĐỂ THANH TOÁN'));
    expect(good.html, isNot(contains('qrserver')));
    expect(good.html, isNot(contains('<script')));
    expect(good.html, isNot(contains('<img src="http')));
  });

  test('wrong amount, damaged, link or paid slip never prints a QR', () {
    expect(slip(qr: buildQr(115000), total: 115001).bankQr, isNull);
    expect(slip(qr: flip(buildQr(115000)), total: 115000).bankQr, isNull);
    expect(
      slip(qr: 'https://pay.payos.vn/web/x', total: 115000).bankQr,
      isNull,
    );
    expect(slip(qr: buildQr(115000), total: 115000, paid: true).bankQr, isNull);
    expect(slip(total: 115000).html, isNot(contains('<svg')));
  });

  testWidgets('preview shows the QR block only when the slip has one', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(400, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final qr = buildQr(115000);
    for (final withQr in [true, false]) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: CustomerReceiptPaper(
                receipt: slip(qr: withQr ? qr : null, total: 115000),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(QrImageView), withQr ? findsOneWidget : findsNothing);
      expect(
        find.text('QUÉT MÃ ĐỂ THANH TOÁN'),
        withQr ? findsOneWidget : findsNothing,
      );
      expect(tester.takeException(), isNull);
    }
  });

  test('writes sample slips for visual review', () {
    final dir = Directory('build/receipt_samples')..createSync(recursive: true);
    File(
      '${dir.path}/unpaid_qr.html',
    ).writeAsStringSync(slip(qr: buildQr(115000), total: 115000).html);
    File(
      '${dir.path}/paid.html',
    ).writeAsStringSync(slip(paid: true, total: 115000).html);
  });

  test('long transaction references are shortened for slips and screens', () {
    expect(
      shortTxnRef('BILLaa0d110c3f15889701b0c534e29043a6'),
      'BILL-E29043A6',
    );
    expect(shortTxnRef('AICOSBCE8B16D3ACB468'), 'AICOS-D3ACB468');
    expect(shortTxnRef('CASH-test'), 'CASH-test');
    expect(shortTxnRef(null), 'Chưa có dữ liệu');
  });

  test('the slip tells until when the QR can be scanned', () {
    final qr = buildQr(115000);
    final with_ = slip(
      qr: qr,
      total: 115000,
      expires: DateTime(2026, 11, 25, 10, 39),
    );
    expect(with_.qrExpiryNote, 'QR có hiệu lực đến 10:39');
    expect(with_.html, contains('QR có hiệu lực đến 10:39'));
    expect(slip(qr: qr, total: 115000).qrExpiryNote, isNull);
    expect(
      slip(total: 115000, expires: DateTime(2026, 11, 25, 10, 39)).qrExpiryNote,
      isNull,
    );
  });

  testWidgets(
    'the preview offers "create QR to print" and reloads the slip with it',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(400, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final qr = buildQr(115000);
      var created = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CustomerReceiptPreview(
              onCreateQr: () async => created++,
              loadReceipt: () async => slip(
                qr: created > 0 ? qr : null,
                total: 115000,
                expires: DateTime(2026, 11, 25, 10, 39),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Tạo QR thanh toán để in'), findsOneWidget);
      expect(find.text('QUÉT MÃ ĐỂ THANH TOÁN'), findsNothing);
      await tester.tap(find.text('Tạo QR thanh toán để in'));
      await tester.pumpAndSettle();
      expect(find.text('Tạo QR thanh toán?'), findsOneWidget);
      await tester.tap(find.text('Không tạo'));
      await tester.pumpAndSettle();
      expect(created, 0);
      await tester.tap(find.text('Tạo QR thanh toán để in'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tạo QR'));
      await tester.pumpAndSettle();
      expect(created, 1);
      expect(find.text('QUÉT MÃ ĐỂ THANH TOÁN'), findsOneWidget);
      expect(find.text('QR có hiệu lực đến 10:39'), findsOneWidget);
      expect(find.text('Tạo QR thanh toán để in'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
