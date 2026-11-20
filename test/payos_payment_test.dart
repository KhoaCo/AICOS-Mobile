import 'dart:convert';
import 'package:aicos_mobile/models/session_backend_bill.dart';
import 'package:aicos_mobile/repositories/main_takeaway_qr_repository.dart';
import 'package:aicos_mobile/screens/session_qr_payment_screen.dart';
import 'package:aicos_mobile/screens/takeaway_qr_payment_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'table_transfer_split_test.dart' show identity, reply;
import 'takeaway_sandbox_test.dart' show sandbox;
import 'session_bill_backend_integration_test.dart'
    show SessionBillApi, backendBill;

Map<String, dynamic> payosOrder(String state) {
  final value = sandbox(state)
    ..['version'] = 3
    ..['providerCode'] = 'PayOS'
    ..['providerIsTest'] = false;
  if (value['attempt'] case final Map attempt) {
    attempt['method'] = 'PayOS';
    attempt['checkoutUrl'] = 'https://pay.payos.vn/web/link';
  }
  value['qrPayload'] = state == 'Pending'
      ? 'https://pay.payos.vn/web/link'
      : null;
  return value;
}

Map<String, dynamic> payosBill({bool paid = false, bool draft = false}) {
  final value =
      backendBill(
          status: draft
              ? 'DRAFT'
              : paid
              ? 'PAID'
              : 'UNPAID',
          paymentStatus: draft
              ? null
              : paid
              ? 'SUCCEEDED'
              : 'PENDING',
        )
        ..['qrProviderCode'] = 'PayOS'
        ..['providerIsTest'] = false;
  if (value['payment'] case final Map payment) {
    payment['method'] = 'QR';
    payment['providerCode'] = 'PayOS';
    payment['checkoutUrl'] = 'https://pay.payos.vn/web/link';
  }
  return value;
}

class PayOsBillApi extends SessionBillApi {
  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.startsWith('/api/v1/payments/bills') &&
        request.method == 'POST') {
      commands.add((
        path: request.url.path,
        key: request.headers['Idempotency-Key'],
        body: request.body,
      ));
      current = payosBill(paid: request.url.path.endsWith('/query'));
      return reply(current);
    }
    return super.handle(request);
  }
}

void main() {
  test(
    'Takeaway payOS recovers a lost create response without a second intent',
    () async {
      var state = 'None';
      var posts = 0;
      final auth = await identity((r) async {
        if (r.method == 'POST') {
          posts++;
          if (!r.url.path.endsWith('/query')) {
            state = 'Pending';
            throw http.ClientException('Controlled ACK loss');
          }
          state = 'Confirmed';
        }
        return reply(payosOrder(state));
      });
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      await repo.create();
      expect(repo.state, 'Unknown');
      await repo.refresh();
      expect(repo.state, 'Pending');
      expect(repo.payload, 'https://pay.payos.vn/web/link');
      await repo.create();
      expect(posts, 1);
      final reopened = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      await reopened.refresh();
      await reopened.queryProvider();
      expect(reopened.state, 'Confirmed');
      expect(posts, 2);
      repo.dispose();
      reopened.dispose();
    },
  );
  test(
    'payOS contract rejects sandbox labels and foreign checkout hosts',
    () async {
      var data = payosOrder('Pending')..['providerIsTest'] = true;
      final auth = await identity((_) async => reply(data));
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'PayOS',
      );
      await repo.refresh();
      expect(repo.payload, isNull);
      expect(repo.canCreate, false);
      data = payosOrder('Pending')
        ..['qrPayload'] = 'https://attacker.invalid/pay';
      await repo.refresh();
      expect(repo.state, 'Unknown');
      repo.dispose();
      final bill = payosBill();
      (bill['payment'] as Map)['checkoutUrl'] = 'http://pay.payos.vn/web/fake';
      expect(() => SessionBackendBill.fromJson(bill), throwsFormatException);
    },
  );
  test(
    'Bill requests backend-selected payOS and refuses replacement of a failed bank attempt',
    () async {
      final api = PayOsBillApi()..current = payosBill(draft: true);
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      await repo.createQr();
      expect(jsonDecode(api.commands.single.body)['providerCode'], 'PayOS');
      expect(repo.bill!.paid, false);
      final failed = payosBill();
      (failed['payment'] as Map)['status'] = 'FAILED';
      expect(SessionBackendBill.fromJson(failed).canCollect, false);
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'Bill payOS $width polls only GET and requires explicit provider query',
      (tester) async {
        await tester.binding.setSurfaceSize(Size(width, 1000));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        final api = PayOsBillApi()..current = payosBill();
        final repo = await api.billRepository();
        addTearDown(repo.dispose);
        await tester.pumpWidget(
          MaterialApp(home: SessionQrPaymentScreen(repository: repo)),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('QR KIỂM THỬ'), findsNothing);
        expect(
          find.bySemanticsLabel('Quét để mở trang thanh toán payOS'),
          findsOneWidget,
        );
        await tester.pump(const Duration(seconds: 16));
        await tester.pumpAndSettle();
        expect(api.commands, isEmpty);
        await tester.scrollUntilVisible(
          find.text('Đối soát với payOS'),
          250,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(find.text('Đối soát với payOS'));
        await tester.pumpAndSettle();
        expect(api.commands.single.path, endsWith('/query'));
        expect(repo.bill!.paid, true);
        expect(repo.closedConfirmed, false);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      },
    );
  }
  testWidgets('Disabled payOS cannot create or masquerade as a sandbox', (
    tester,
  ) async {
    final data = payosOrder('None')
      ..['available'] = false
      ..['canCreate'] = false;
    final auth = await identity((_) async => reply(data));
    final repo = MainTakeawayQrRepository(
      auth,
      'order-id',
      'branch-id',
      providerCode: 'PayOS',
    );
    await tester.pumpWidget(
      MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Tạo QR payOS'), findsNothing);
    expect(find.textContaining('chưa cấu hình đầy đủ payOS'), findsOneWidget);
    expect(find.textContaining('SANDBOX'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });
}
