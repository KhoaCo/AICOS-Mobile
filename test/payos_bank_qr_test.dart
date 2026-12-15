import 'package:aicos_mobile/models/session_backend_bill.dart';
import 'package:aicos_mobile/repositories/main_takeaway_qr_repository.dart';
import 'package:aicos_mobile/screens/session_qr_payment_screen.dart';
import 'package:aicos_mobile/widgets/billing/session_bill_backend_panel.dart';
import 'package:aicos_mobile/screens/takeaway_qr_payment_screen.dart';
import 'package:aicos_mobile/utils/vietqr_payload.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aicos_mobile/widgets/billing/payment_checkout_qr.dart';
import 'payos_payment_test.dart' show payosBill, payosOrder, PayOsBillApi;
import 'package:http/http.dart' as http;
import 'table_transfer_split_test.dart' show identity, reply;

String _f(String tag, String value) =>
    '$tag${value.length.toString().padLeft(2, '0')}$value';

/// A structurally valid dynamic VietQR with the correct CRC.
String buildQr(int amount, {String description = 'AICOS1234'}) {
  final body =
      '${_f('00', '01')}${_f('01', '12')}'
      '${_f('38', _f('00', 'A000000727') + _f('01', _f('00', '970415') + _f('01', '0123456789')) + _f('02', 'QRIBFTTA'))}'
      '${_f('53', '704')}${_f('54', '$amount')}${_f('58', 'VN')}${_f('62', _f('08', description))}6304';
  return body + vietQrCrc(body);
}

String flip(String qr) =>
    qr.substring(0, qr.length - 1) + (qr.endsWith('0') ? '1' : '0');

Map<String, dynamic> orderWithQr(String state, String? qr, [String? format]) =>
    payosOrder(state)
      ..['bankQrPayload'] = qr
      ..['bankQrFormat'] = qr == null ? null : (format ?? vietQrFormat);

Map<String, dynamic> billWithQr(String? qr, {String status = 'PENDING'}) {
  final value = payosBill();
  (value['payment'] as Map)
    ..['status'] = status
    ..['bankQrPayload'] = qr
    ..['bankQrFormat'] = qr == null ? null : vietQrFormat;
  return value;
}

Finder qrFinder(String data) => find.byWidgetPredicate(
  (w) => w is PaymentCheckoutQr && w.data == data,
  description: 'QR for $data',
);

void main() {
  test('CRC matches the published check value', () {
    expect(vietQrCrc('123456789'), '29B1');
  });

  group('isVietQrPayload', () {
    test('accepts a dynamic QR for exactly this amount', () {
      expect(isVietQrPayload(buildQr(50000), amount: 50000), isTrue);
    });
    test('rejects other amount, bad CRC, links and damaged text', () {
      expect(isVietQrPayload(buildQr(50000), amount: 50001), isFalse);
      expect(isVietQrPayload(flip(buildQr(50000)), amount: 50000), isFalse);
      expect(isVietQrPayload(null, amount: 50000), isFalse);
      expect(isVietQrPayload('', amount: 50000), isFalse);
      expect(
        isVietQrPayload('https://pay.payos.vn/web/link', amount: 50000),
        isFalse,
      );
      expect(isVietQrPayload('${buildQr(50000)}0', amount: 50000), isFalse);
      expect(isVietQrPayload('é' * 60, amount: 50000), isFalse);
      expect(isVietQrPayload('0' * 600, amount: 50000), isFalse);
    });
    test('rejects a static QR and a non-VND or non-VN one', () {
      String resign(String body) => body + vietQrCrc(body);
      final body = buildQr(50000).replaceFirst(RegExp(r'6304....$'), '6304');
      expect(
        isVietQrPayload(
          resign(body.replaceFirst('010212', '010211')),
          amount: 50000,
        ),
        isFalse,
      );
      expect(
        isVietQrPayload(
          resign(body.replaceFirst('5303704', '5303840')),
          amount: 50000,
        ),
        isFalse,
      );
      expect(
        isVietQrPayload(
          resign(body.replaceFirst('5802VN', '5802US')),
          amount: 50000,
        ),
        isFalse,
      );
    });
  });

  group('Takeaway', () {
    Future<MainTakeawayQrRepository> load(Map<String, dynamic> data) async {
      final auth = await identity((_) async => reply(data));
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      await repo.refresh();
      addTearDown(repo.dispose);
      return repo;
    }

    test('keeps the checkout link and exposes the verified bank QR', () async {
      final qr = buildQr(50000);
      final repo = await load(orderWithQr('Pending', qr));
      expect(repo.payload, 'https://pay.payos.vn/web/link');
      expect(repo.bankQrPayload, qr);
    });

    test('never exposes an unverified, wrong-format or final QR', () async {
      expect(
        (await load(orderWithQr('Pending', buildQr(50001)))).bankQrPayload,
        isNull,
      );
      expect(
        (await load(
          orderWithQr('Pending', flip(buildQr(50000))),
        )).bankQrPayload,
        isNull,
      );
      expect(
        (await load(
          orderWithQr('Pending', buildQr(50000), 'Other'),
        )).bankQrPayload,
        isNull,
      );
      expect(
        (await load(
          orderWithQr('Pending', 'https://pay.payos.vn/web/link'),
        )).bankQrPayload,
        isNull,
      );
      expect(
        (await load(orderWithQr('Confirmed', buildQr(50000)))).bankQrPayload,
        isNull,
      );
      expect((await load(payosOrder('Pending'))).bankQrPayload, isNull);
    });

    testWidgets('shows the bank QR instead of the checkout QR', (tester) async {
      final qr = buildQr(50000);
      final auth = await identity(
        (_) async => reply(orderWithQr('Pending', qr)),
      );
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(qrFinder(qr), findsOneWidget);
      expect(qrFinder('https://pay.payos.vn/web/link'), findsNothing);
      expect(find.textContaining('Quét bằng ứng dụng ngân hàng'), findsWidgets);
      expect(find.textContaining('Chưa có QR ngân hàng'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('falls back to the labelled checkout QR without a bank QR', (
      tester,
    ) async {
      final auth = await identity((_) async => reply(payosOrder('Pending')));
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(qrFinder('https://pay.payos.vn/web/link'), findsOneWidget);
      expect(find.textContaining('Chưa có QR ngân hàng'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Bill', () {
    test('parses and verifies the bank QR of a pending payOS attempt', () {
      final qr = buildQr(235000);
      final payment = SessionBackendBill.fromJson(billWithQr(qr)).payment!;
      expect(payment.checkoutUrl, 'https://pay.payos.vn/web/link');
      expect(payment.verifiedBankQr, qr);
    });

    test('never verifies a wrong-amount, damaged or settled QR', () {
      expect(
        SessionBackendBill.fromJson(
          billWithQr(buildQr(1000)),
        ).payment!.verifiedBankQr,
        isNull,
      );
      expect(
        SessionBackendBill.fromJson(
          billWithQr(flip(buildQr(235000))),
        ).payment!.verifiedBankQr,
        isNull,
      );
      expect(
        SessionBackendBill.fromJson(
          billWithQr(buildQr(235000), status: 'SUCCEEDED'),
        ).payment!.verifiedBankQr,
        isNull,
      );
      expect(
        SessionBackendBill.fromJson(billWithQr(null)).payment!.verifiedBankQr,
        isNull,
      );
    });

    testWidgets('shows the bank QR and no checkout QR', (tester) async {
      final qr = buildQr(235000);
      await tester.binding.setSurfaceSize(const Size(400, 2400));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = PayOsBillApi()..current = billWithQr(qr);
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: SessionQrPaymentScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(qrFinder(qr), findsOneWidget);
      expect(qrFinder('https://pay.payos.vn/web/link'), findsNothing);
      expect(find.textContaining('Chưa có QR ngân hàng'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets(
      'falls back to the labelled checkout QR when none is verified',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final api = PayOsBillApi()..current = billWithQr(buildQr(1000));
        final repo = await api.billRepository();
        addTearDown(repo.dispose);
        await tester.pumpWidget(
          MaterialApp(home: SessionQrPaymentScreen(repository: repo)),
        );
        await tester.pumpAndSettle();
        expect(qrFinder('https://pay.payos.vn/web/link'), findsOneWidget);
        expect(find.textContaining('Chưa có QR ngân hàng'), findsOneWidget);
        await tester.pumpWidget(const SizedBox());
      },
    );
  });

  group('Cancel QR for cash', () {
    Map<String, dynamic> released() => payosOrder('Released')
      ..['qrPayload'] = null
      ..['attempt'] = null
      ..['canCreate'] = false;

    test('Hệ thống-confirmed cancel moves the order to Released', () async {
      var cancelled = false;
      final auth = await identity((r) async {
        if (r.method == 'POST') {
          expect(r.url.path, endsWith('/cancel'));
          cancelled = true;
          return reply(released());
        }
        return reply(
          cancelled ? released() : orderWithQr('Pending', buildQr(50000)),
        );
      });
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      addTearDown(repo.dispose);
      await repo.refresh();
      expect(repo.canCancelQr, isTrue);
      await repo.cancelQr();
      expect(cancelled, isTrue);
      expect(repo.state, 'Released');
      expect(repo.released, isTrue);
      expect(repo.canCancelQr, isFalse);
      expect(repo.bankQrPayload, isNull);
    });

    test('A refused cancel keeps the QR and explains why', () async {
      final auth = await identity((r) async {
        if (r.method == 'POST') {
          return reply({
            'errorCode': 'payment.payos_paid',
            'message': 'x',
          }, 409);
        }
        return reply(orderWithQr('Pending', buildQr(50000)));
      });
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      addTearDown(repo.dispose);
      await repo.refresh();
      await repo.cancelQr();
      expect(repo.state, isNot('Released'));
      expect(repo.error, contains('đã có tiền'));
    });

    testWidgets('The screen offers the cancel button only while pending', (
      tester,
    ) async {
      final auth = await identity(
        (_) async => reply(orderWithQr('Pending', buildQr(50000))),
      );
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.text('Hủy QR, thu tiền mặt'), findsOneWidget);
      await tester.tap(find.text('Hủy QR, thu tiền mặt'));
      await tester.pumpAndSettle();
      expect(find.text('Hủy QR payOS?'), findsOneWidget);
      await tester.tap(find.text('Giữ QR'));
      await tester.pumpAndSettle();
      expect(repo.state, 'Pending');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('A released order says cash can be taken and shows no QR', (
      tester,
    ) async {
      final auth = await identity((_) async => reply(released()));
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      addTearDown(repo.dispose);
      await tester.pumpWidget(
        MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Đã hủy QR payOS'), findsOneWidget);
      expect(find.text('Hủy QR, thu tiền mặt'), findsNothing);
      expect(find.byType(PaymentCheckoutQr), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });
  });

  group('Cancel Bill QR for cash', () {
    test('A hệ thống-confirmed cancel releases the bill for cash', () async {
      final api = await _CancelApi.make();
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      expect(repo.canCancelQr, isTrue);
      await repo.cancelQr();
      expect(api.cancelPosts, 1);
      expect(repo.bill!.payment!.released, isTrue);
      expect(repo.bill!.canCollect, isTrue);
      expect(repo.canCancelQr, isFalse);
    });

    test('A refused cancel keeps the QR and says why', () async {
      final api = await _CancelApi.make(
        failWith: 409,
        code: 'payment.payos_paid',
      );
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      await repo.cancelQr();
      expect(repo.bill!.pending, isTrue);
      expect(repo.bill!.payment!.released, isFalse);
      expect(repo.error, contains('đã có tiền'));
    });

    testWidgets(
      'The QR screen offers cancel and leaves after a confirmed cancel',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final api = await _CancelApi.make();
        final repo = await api.billRepository();
        addTearDown(repo.dispose);
        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push<void>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => SessionQrPaymentScreen(repository: repo),
                  ),
                ),
                child: const Text('Mở'),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Mở'));
        await tester.pumpAndSettle();
        expect(find.text('Hủy QR, thu tiền mặt'), findsOneWidget);
        await tester.tap(find.text('Hủy QR, thu tiền mặt'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Hủy QR'));
        await tester.pumpAndSettle();
        expect(api.cancelPosts, 1);
        expect(find.text('Hủy QR, thu tiền mặt'), findsNothing);
        expect(find.byType(SessionQrPaymentScreen), findsNothing);
      },
    );
  });

  group('QR on the Bill itself', () {
    for (final showQr in [true, false]) {
      testWidgets('Bill panel showQr=$showQr', (tester) async {
        await tester.binding.setSurfaceSize(const Size(400, 2400));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final qr = buildQr(235000);
        final api = PayOsBillApi()..current = billWithQr(qr);
        final repo = await api.billRepository();
        addTearDown(repo.dispose);
        await repo.refresh();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: SessionBillBackendPanel(
                  repository: repo,
                  onRetry: null,
                  onRefresh: null,
                  onClose: null,
                  showQr: showQr,
                ),
              ),
            ),
          ),
        );
        await tester.pump();
        expect(qrFinder(qr), showQr ? findsOneWidget : findsNothing);
        await tester.pumpWidget(const SizedBox());
      });
    }
  });
}

class _CancelApi extends PayOsBillApi {
  _CancelApi({this.failWith, this.code});
  final int? failWith;
  final String? code;
  int cancelPosts = 0;

  static Future<_CancelApi> make({int? failWith, String? code}) async {
    final value = _CancelApi(failWith: failWith, code: code);
    value.current = billWithQr(buildQr(235000));
    return value;
  }

  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'POST' && request.url.path.endsWith('/cancel')) {
      cancelPosts++;
      if (failWith != null) {
        return reply({'errorCode': code, 'message': 'x'}, failWith!);
      }
      final released = payosBill();
      (released['payment'] as Map)
        ..['status'] = 'FAILED'
        ..['released'] = true
        ..['checkoutUrl'] = null;
      current = released;
      return reply(released);
    }
    return super.handle(request);
  }
}
