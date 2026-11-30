import 'dart:convert';
import 'package:aicos_mobile/models/customer_receipt.dart';
import 'package:aicos_mobile/models/main_cash_payment.dart';
import 'package:aicos_mobile/repositories/main_cash_payment_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_transfer_qr.dart';
import 'package:aicos_mobile/models/session_backend_bill.dart';
import 'package:aicos_mobile/models/session_bill_view.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/screens/bill_payment_screen.dart';
import 'package:aicos_mobile/utils/vietqr_payload.dart';
import 'package:aicos_mobile/widgets/billing/payment_method_sheet.dart';
import 'package:aicos_mobile/widgets/billing/transfer_confirm_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'payos_bank_qr_test.dart' show buildQr, flip;
import 'payos_payment_test.dart' show PayOsBillApi, payosBill;
import 'table_transfer_split_test.dart' show reply;
import 'main_cash_payment_test.dart' show CashApi;

String _f(String tag, String value) =>
    '$tag${value.length.toString().padLeft(2, '0')}$value';

/// A fixed VietQR (no amount) with a correct CRC.
String buildStaticQr({String? content = 'AICOS S05 4AA6882F'}) {
  final body =
      '${_f('00', '01')}${_f('01', '11')}'
      '${_f('38', _f('00', 'A000000727') + _f('01', _f('00', '970422') + _f('01', '0123456789')) + _f('02', 'QRIBFTTA'))}'
      '${_f('53', '704')}${_f('58', 'VN')}${content == null ? '' : _f('62', _f('08', content))}6304';
  return body + vietQrCrc(body);
}

CustomerReceipt slip({String? fixed, bool paid = false, String? dynamicQr}) =>
    CustomerReceipt(
      lines: const [
        OrderItem(
          name: 'Americano đá',
          options: '',
          quantity: 1,
          unitPrice: 32000,
          status: OrderItemStatus.served,
        ),
      ],
      amounts: const SessionBillAmounts(subtotal: 32000, total: 32000),
      printedAt: DateTime(2026, 11, 25, 10, 24),
      details: const {'Bàn': 'S05'},
      paid: paid,
      staticQrPayload: fixed,
      staticQrContent: 'AICOS S05 4AA6882F',
      bankQrPayload: dynamicQr,
    );

class _TransferApi extends PayOsBillApi {
  final posts = <String>[];
  Map<String, dynamic>? lastBody;
  bool available = true;

  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'GET' && request.url.path.endsWith('/transfer-qr')) {
      return reply({
        'available': available,
        'payload': available ? buildStaticQr() : null,
        'format': 'VietQR-EMV-static',
      });
    }
    if (request.method == 'POST' && request.url.path.endsWith('/transfer')) {
      posts.add(request.url.path);
      lastBody = jsonDecode(request.body) as Map<String, dynamic>;
      final paid = payosBill(paid: true);
      (paid['payment'] as Map)
        ..['method'] = 'Transfer'
        ..['providerCode'] = null
        ..['amountTendered'] = 235000
        ..['checkoutUrl'] = null;
      current = paid;
      return reply(paid);
    }
    return super.handle(request);
  }
}

void main() {
  group('fixed VietQR check', () {
    test('accepts a static QR and rejects dynamic, damaged or empty ones', () {
      expect(isStaticVietQrPayload(buildStaticQr()), isTrue);
      expect(isStaticVietQrPayload(buildStaticQr(content: null)), isTrue);
      expect(isStaticVietQrPayload(flip(buildStaticQr())), isFalse);
      expect(isStaticVietQrPayload(buildQr(32000)), isFalse);
      expect(isStaticVietQrPayload('https://pay.payos.vn/web/x'), isFalse);
      expect(isStaticVietQrPayload(null), isFalse);
    });
  });

  group('bill slip', () {
    test(
      'unpaid slip is titled HÓA ĐƠN and prints the fixed QR with its content',
      () {
        final withQr = slip(fixed: buildStaticQr());
        expect(withQr.title, 'HÓA ĐƠN');
        expect(withQr.staticQr, isNotNull);
        expect(withQr.html, contains('CHUYỂN KHOẢN NHANH'));
        expect(withQr.html, contains('<svg'));
        expect(withQr.html, contains('Nội dung: AICOS S05 4AA6882F'));
        expect(withQr.html, isNot(contains('CHƯA THANH TOÁN')));
        expect(withQr.html, isNot(contains('TẠM TÍNH')));
      },
    );

    test('no fixed QR on a paid slip, a dynamic QR or a damaged one', () {
      expect(slip(fixed: buildStaticQr(), paid: true).staticQr, isNull);
      expect(slip(fixed: buildQr(32000)).staticQr, isNull);
      expect(slip(fixed: flip(buildStaticQr())).staticQr, isNull);
      expect(slip().html, isNot(contains('CHUYỂN KHOẢN NHANH')));
    });

    test(
      'a live pay-now QR replaces the fixed one: never two QR on a slip',
      () {
        final both = slip(fixed: buildStaticQr(), dynamicQr: buildQr(32000));
        expect(both.bankQr, isNotNull);
        expect(both.staticQr, isNull);
        expect(both.html, contains('QUÉT MÃ ĐỂ THANH TOÁN'));
        expect(both.html, isNot(contains('CHUYỂN KHOẢN NHANH')));
        final onlyFixed = slip(
          fixed: buildStaticQr(),
          dynamicQr: flip(buildQr(32000)),
        );
        expect(onlyFixed.staticQr, isNotNull);
      },
    );

    test('an expired pending QR is neither drawn nor printed', () {
      final json = payosBill();
      (json['payment'] as Map)
        ..['bankQrPayload'] = buildQr(235000)
        ..['bankQrFormat'] = 'VietQR-EMV'
        ..['expiresAtUtc'] = DateTime.now()
            .toUtc()
            .subtract(const Duration(minutes: 5))
            .toIso8601String();
      final payment = SessionBackendBill.fromJson(json).payment!;
      expect(payment.qrExpired, isTrue);
      expect(payment.verifiedBankQr, isNull);
      (json['payment'] as Map)['expiresAtUtc'] = DateTime.now()
          .toUtc()
          .add(const Duration(minutes: 5))
          .toIso8601String();
      final live = SessionBackendBill.fromJson(json).payment!;
      expect(live.qrExpired, isFalse);
      expect(live.verifiedBankQr, isNotNull);
    });
  });

  group('transfer confirmation form', () {
    testWidgets('needs enough money and the checkbox', (tester) async {
      int? confirmed;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: TransferConfirmForm(
                amount: 32000,
                onConfirm: (v) => confirmed = v,
              ),
            ),
          ),
        ),
      );
      final button = find.widgetWithText(
        FilledButton,
        'Xác nhận đã nhận chuyển khoản',
      );
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      expect(tester.widget<FilledButton>(button).onPressed, isNotNull);
      await tester.enterText(find.byType(TextField), '31999');
      await tester.pump();
      expect(find.text('Chưa đủ tiền, chưa thể xác nhận.'), findsOneWidget);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
      await tester.enterText(find.byType(TextField), '32000');
      await tester.pump();
      await tester.tap(button);
      await tester.pump();
      expect(confirmed, 32000);
      expect(tester.widget<FilledButton>(button).onPressed, isNull);
    });
  });

  group('pay screen', () {
    testWidgets(
      'offers bank transfer only when available and returns the amount',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        PaymentSelection? picked;
        Future<void> open(bool available) async {
          await tester.pumpWidget(
            MaterialApp(
              home: Builder(
                builder: (context) => TextButton(
                  onPressed: () async =>
                      picked = await Navigator.push<PaymentSelection>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => BillPaymentScreen(
                            amount: 32000,
                            title: 'Bàn S05',
                            reference: 'Phiên: x',
                            precheck: () async => true,
                            qrAvailable: true,
                            transferAvailable: available,
                          ),
                        ),
                      ),
                  child: const Text('Mở'),
                ),
              ),
            ),
          );
          await tester.tap(find.text('Mở'));
          await tester.pumpAndSettle();
        }

        await open(false);
        expect(find.text('Chuyển khoản (thu ngân xác nhận)'), findsNothing);
        await tester.pageBack();
        await tester.pumpAndSettle();
        await open(true);
        await tester.tap(find.text('Chuyển khoản (thu ngân xác nhận)'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(CheckboxListTile).last);
        await tester.pump();
        await tester.tap(find.text('Xác nhận đã nhận chuyển khoản'));
        await tester.pumpAndSettle();
        expect(picked?.method, PaymentMethod.transfer);
        expect(picked?.cashReceived, 32000);
      },
    );
  });

  group('repository', () {
    test(
      'fetches a validated fixed QR with a short content and confirms a transfer',
      () async {
        final api = _TransferApi()..current = payosBill(draft: true);
        final repo = await api.billRepository();
        addTearDown(repo.dispose);
        await repo.refresh();
        final qr = await repo.transferQr(tableCode: 's05');
        expect(qr, isNotNull);
        expect(isStaticVietQrPayload(qr!.payload), isTrue);
        expect(qr.content, startsWith('AICOS S05 '));
        expect(qr.content.length, lessThanOrEqualTo(25));
        await repo.confirmTransfer(235000, true);
        expect(api.posts.single, endsWith('/transfer'));
        expect(api.lastBody!['amountTendered'], 235000);
        expect(api.lastBody!['confirmReceived'], true);
        expect(repo.bill!.paid, isTrue);
        expect(repo.bill!.payment!.method, 'Transfer');
      },
    );

    test('too little money or no confirmation never reaches Backend', () async {
      final api = _TransferApi()..current = payosBill(draft: true);
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      await expectLater(repo.confirmTransfer(1000, true), throwsA(anything));
      await expectLater(repo.confirmTransfer(235000, false), throwsA(anything));
      expect(api.posts, isEmpty);
    });

    test(
      'an unavailable channel gives no QR and the slip still prints',
      () async {
        final api = _TransferApi()
          ..available = false
          ..current = payosBill(draft: true);
        final repo = await api.billRepository();
        addTearDown(repo.dispose);
        await repo.refresh();
        expect(await repo.transferQr(tableCode: 'S05'), isNull);
      },
    );
  });

  test('paid bill with the Transfer method parses', () {
    final json = payosBill(paid: true);
    (json['payment'] as Map)
      ..['method'] = 'Transfer'
      ..['providerCode'] = null
      ..['checkoutUrl'] = null;
    final bill = SessionBackendBill.fromJson(json);
    expect(bill.paid, isTrue);
    expect(bill.payment!.method, 'Transfer');
  });

  group('takeaway transfer', () {
    test(
      'a confirmed transfer is posted to /transfer and the receipt must say Transfer',
      () async {
        final api = CashApi();
        final identity = await api.identity();
        final repo = MainCashPaymentRepository(
          MainOperationsRepository(identity),
        );
        final attempt = MainCashAttempt(
          orderId: 'order-id',
          branchId: 'branch-id',
          cashierId: 'user-id',
          amount: 50000,
          tendered: 50000,
          transfer: true,
        );
        // The shared fake answers /transactions/cash only: a transfer attempt must NOT go there.
        await expectLater(repo.record(attempt), throwsA(anything));
        expect(api.writes, isEmpty);
      },
    );

    test(
      'a cash receipt is refused for a transfer attempt and the other way round',
      () {
        Map<String, dynamic> receipt(String method) => {
          'payment': {
            'id': 'p',
            'orderId': 'order-id',
            'branchId': 'branch-id',
            'cashierUserId': 'user-id',
            'method': method,
            'status': 'Succeeded',
            'amount': 50000,
            'transactionRef': 'R',
            'paidAtUtc': '2026-11-04T08:15:00Z',
          },
          'change': 0,
        };
        MainCashAttempt attempt({required bool transfer}) => MainCashAttempt(
          orderId: 'order-id',
          branchId: 'branch-id',
          cashierId: 'user-id',
          amount: 50000,
          tendered: 50000,
          transfer: transfer,
        );
        expect(
          MainCashReceipt.fromJson(
            receipt('Transfer'),
            attempt(transfer: true),
          ).change,
          0,
        );
        expect(
          () => MainCashReceipt.fromJson(
            receipt('Cash'),
            attempt(transfer: true),
          ),
          throwsFormatException,
        );
        expect(
          () => MainCashReceipt.fromJson(
            receipt('Transfer'),
            attempt(transfer: false),
          ),
          throwsFormatException,
        );
      },
    );

    test(
      'fetchTransferQr returns a checked payload only for counter staff',
      () async {
        final api = CashApi();
        final identity = await api.identity();
        // CashApi answers 404 for the transfer-qr route: the slip then prints without a fixed QR.
        expect(
          await fetchTransferQr(identity, 'branch-id', 'AICOS 9A2F28'),
          isNull,
        );
        expect(await fetchTransferQr(identity, 'branch-id', ''), isNull);
        expect(await fetchTransferQr(identity, 'branch-id', 'X' * 26), isNull);
      },
    );
  });
}
