import 'dart:convert';
import 'package:aicos_mobile/repositories/main_takeaway_qr_repository.dart';
import 'package:aicos_mobile/screens/takeaway_qr_payment_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'table_transfer_split_test.dart' show identity, reply;

Map<String, dynamic> sandbox(String state) => {
  'version': 2,
  'orderId': 'order-id',
  'branchId': 'branch-id',
  'amount': 50000,
  'providerCode': 'ZaloPay',
  'providerIsTest': true,
  'available': true,
  'state': state,
  'canCreate': state == 'None',
  'attempt': state == 'None'
      ? null
      : {
          'id': 'payment-id',
          'orderId': 'order-id',
          'branchId': 'branch-id',
          'amount': 50000,
          'method': 'ZaloPay',
          'status': state == 'Confirmed' ? 'Succeeded' : 'Pending',
          'transactionRef': 'test-ref',
          'paidAtUtc': state == 'Confirmed' ? '2026-11-19T02:00:00Z' : null,
          'requiresReconciliation': false,
          'refundedAmount': 0,
          'checkoutUrl':
              'https://qcgateway.zalopay.vn/openinapp?order=test-ref',
        },
  'qrPayload': state == 'Pending'
      ? 'https://qcgateway.zalopay.vn/openinapp?order=test-ref'
      : null,
};
void main() {
  test(
    'create recovers by order; explicit provider query is separate from read polling',
    () async {
      var state = 'None';
      final requests = <http.Request>[];
      final auth = await identity((r) async {
        requests.add(r);
        if (r.method == 'POST') {
          state = r.url.path.endsWith('/query') ? 'Confirmed' : 'Pending';
        }
        return reply(sandbox(state));
      });
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'ZaloPay',
      );
      await repo.refresh();
      await repo.create();
      expect(repo.state, 'Pending');
      expect(repo.payload, startsWith('https://qcgateway.zalopay.vn/'));
      final posts = requests.where((r) => r.method == 'POST').length;
      await repo.refresh();
      expect(requests.where((r) => r.method == 'POST').length, posts);
      await repo.queryProvider();
      expect(repo.state, 'Confirmed');
      expect(repo.canCreate, isFalse);
      expect(requests.last.url.path, endsWith('/online/payment-id/query'));
      expect(
        jsonDecode(
          requests.firstWhere((r) => r.method == 'POST').body,
        )['amount'],
        50000,
      );
      repo.dispose();
    },
  );
  test(
    'foreign checkout and Mock response cannot masquerade as ZaloPay',
    () async {
      var value = sandbox('Pending')
        ..['qrPayload'] = 'https://attacker.invalid/pay';
      final auth = await identity((_) async => reply(value));
      final repo = MainTakeawayQrRepository(
        auth,
        'order-id',
        'branch-id',
        providerCode: 'ZaloPay',
      );
      await repo.refresh();
      expect(repo.state, 'Unknown');
      expect(repo.payload, isNull);
      value = sandbox('Pending')
        ..['version'] = 1
        ..['providerCode'] = 'Mock';
      await repo.refresh();
      expect(repo.available, isFalse);
      repo.dispose();
    },
  );
  testWidgets('sandbox UI keeps current layout and no manual success action', (
    tester,
  ) async {
    final auth = await identity((_) async => reply(sandbox('Pending')));
    final repo = MainTakeawayQrRepository(
      auth,
      'order-id',
      'branch-id',
      providerCode: 'ZaloPay',
    );
    await tester.pumpWidget(
      MaterialApp(home: TakeawayQrPaymentScreen(repository: repo)),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('ZALOPAY SANDBOX'), findsOneWidget);
    expect(find.text('Đối soát với ZaloPay sandbox'), findsOneWidget);
    expect(repo.state, 'Pending');
    await tester.pumpWidget(const SizedBox());
    repo.dispose();
  });
}
