import 'package:aicos_mobile/models/main_identity.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/main_settlement.dart';
import 'package:aicos_mobile/screens/main_order_detail_screen.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/services/takeaway_receipt_document.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show userJson;
import 'session_bill_backend_integration_test.dart'
    show SessionBillApi, backendBill;

class CashierApi extends SessionBillApi {
  String orderSession = 'session-1';
  bool closeOffline = false;
  int perOrderFinancialReads = 0;
  @override
  Map<String, dynamic> order() => {
    ...super.order(),
    'tableSessionId': orderSession,
    'paymentStatus': 'Paid',
  };
  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.contains('/transactions') ||
        request.url.path.endsWith('/settlement')) {
      perOrderFinancialReads++;
    }
    if (closeOffline && request.url.path.endsWith('/close-eligibility')) {
      return http.Response('{}', 503);
    }
    if (request.url.path.endsWith('/history')) {
      return jsonResponse({
        'billId': 'bill-1',
        'sessionId': 'session-1',
        'branchId': 'branch-id',
        'attempts': [],
        'events': [],
        'hasMore': false,
      });
    }
    return super.handle(request);
  }
}

MainSettlement settlement(String state, {int net = 0}) =>
    MainSettlement.fromJson({
      'orderId': 'order-1',
      'branchId': 'branch-id',
      'state': state,
      'netReceived': net,
      'hasPendingPayments': false,
      'hasUnresolvedRefunds': false,
    });
Map<String, dynamic> takeaway({bool paid = false}) => {
  ...mainOrder(),
  'type': 'Takeaway',
  'tableId': null,
  'tableSessionId': null,
  'paymentStatus': paid ? 'Paid' : 'Unpaid',
  'originalAmount': 20000,
  'discountAmount': 0,
};
Map<String, dynamic> receipt() => {
  'id': 'payment-1',
  'orderId': 'order-1',
  'branchId': 'branch-id',
  'amount': 20000,
  'method': 'Cash',
  'status': 'Succeeded',
  'transactionRef': 'CASH-test',
  'paidAtUtc': '2026-11-14T03:00:00Z',
  'refundedAmount': 0,
  'requiresReconciliation': false,
};

void main() {
  test('SERVER plus CASHIER can collect without switching role', () {
    final identity = MainIdentity.fromJson({
      ...userJson(),
      'role': 'Server',
      'roles': ['Server', 'Cashier'],
    });
    expect(identity.canOperateCounter, isTrue);
    expect(identity.isSupportedStaff, isTrue);
    expect(identity.roleLabel, 'Thu ngân');
  });
  test(
    'paid bill survives failed close-eligibility read and remains unclosable',
    () async {
      final api = CashierApi()
        ..closeOffline = true
        ..current = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
      final repo = await api.billRepository();
      await repo.refresh();
      expect(repo.bill!.paid, isTrue);
      expect(repo.closeError, isNotNull);
      expect(repo.canClose, isFalse);
      expect(api.commands, isEmpty);
      repo.dispose();
    },
  );
  test('ambiguous Cash cannot be replayed by a signed-out actor', () async {
    final api = CashierApi()..failures = 1;
    final repo = await api.billRepository();
    await repo.refresh();
    await expectLater(repo.collectCash(300000, true), throwsException);
    expect(repo.hasUncertainRequest, isTrue);
    await repo.operations.identity.logout();
    final count = api.commands.length;
    await expectLater(repo.retryUncertain(), throwsException);
    expect(api.commands, hasLength(count));
    repo.dispose();
  });
  test(
    'receipt preview requires actual matching paid proof and has no debt line',
    () {
      final order = MainOrder.fromJson(takeaway(paid: true));
      expect(
        () => TakeawayReceiptDocument(order, [], null, paid: true),
        throwsFormatException,
      );
      final document = TakeawayReceiptDocument(
        order,
        [receipt()],
        settlement('Settled', net: 20000),
        paid: true,
      );
      expect(document.html, isNot(contains('ĐÃ THANH TOÁN')));
      expect(document.html, contains('CASH-test'));
      expect(document.html, isNot(contains('Còn phải thu')));
      expect(
        () => TakeawayReceiptDocument(
          order,
          [
            {...receipt(), 'branchId': 'foreign'},
          ],
          settlement('Settled', net: 20000),
          paid: true,
        ),
        throwsFormatException,
      );
    },
  );
  test(
    'estimate escapes notes, refuses fractional money and cannot mark paid orders unpaid',
    () {
      final json = takeaway();
      (json['items'] as List).first['note'] = '<script>alert(1)</script>';
      final document = TakeawayReceiptDocument(
        MainOrder.fromJson(json),
        [],
        settlement('AwaitingPayment'),
        paid: false,
      );
      expect(document.html, contains('&lt;script&gt;'));
      expect(document.html, isNot(contains('<script>')));
      expect(
        () => MainOrder.fromJson({...takeaway(), 'finalAmount': 1.5}),
        throwsFormatException,
      );
      expect(
        () => TakeawayReceiptDocument(
          MainOrder.fromJson(takeaway(paid: true)),
          [receipt()],
          settlement('Settled', net: 20000),
          paid: false,
        ),
        throwsFormatException,
      );
    },
  );
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'dine-in uses original session Bill and no order collection at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 960);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final api = CashierApi();
        final repo = await api.billRepository();
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(
                context,
              ).copyWith(textScaler: const TextScaler.linear(1.3)),
              child: child!,
            ),
            home: MainOrderDetailScreen(
              orderId: 'order-1',
              branchId: 'branch-id',
              repository: repo.operations,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Thanh toán: Chưa thanh toán'), findsOneWidget);
        expect(find.text('Phiên: session-1'), findsOneWidget);
        expect(find.text('Thanh toán'), findsNothing);
        expect(api.perOrderFinancialReads, 0);
        await tester.tap(find.text('Xem hóa đơn phiên bàn'));
        await tester.pumpAndSettle();
        expect(find.byType(SessionBillDetailScreen), findsOneWidget);
        expect(api.commands, isEmpty);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
        repo.dispose();
      },
    );
  }
  testWidgets(
    'old session order cannot open or collect against the new table session',
    (tester) async {
      final api = CashierApi()..orderSession = 'old-session';
      final repo = await api.billRepository();
      await tester.pumpWidget(
        MaterialApp(
          home: MainOrderDetailScreen(
            orderId: 'order-1',
            branchId: 'branch-id',
            repository: repo.operations,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xem hóa đơn phiên bàn'));
      await tester.pumpAndSettle();
      expect(find.byType(SessionBillDetailScreen), findsNothing);
      expect(
        find.textContaining('Không dùng hóa đơn của phiên mới'),
        findsOneWidget,
      );
      expect(api.commands, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
      repo.dispose();
    },
  );
}
