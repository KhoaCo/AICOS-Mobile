import 'dart:convert';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/main_cash_payment.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_cash_payment_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_order_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/main_cash_payment_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'main_identity_repository_test.dart' show repository, authResponse;

class CashApi {
  bool paid = false, loseFirstResponse = false, supportsCash = true;
  String role = 'Cashier',
      orderStatus = 'Ready',
      settlementState = 'AwaitingPayment';
  final writes = <http.Request>[];
  Map<String, dynamic> order() => {
    'id': 'order-id',
    'branchId': 'branch-id',
    'orderCode': 'ORD-TEST',
    'type': 'Takeaway',
    'status': orderStatus,
    'paymentStatus': paid ? 'Paid' : 'Unpaid',
    'finalAmount': 50000,
    'createdAtUtc': '2026-11-04T08:00:00Z',
    'items': [],
  };
  Map<String, dynamic> receipt({int change = 50000}) => {
    'payment': {
      'id': 'payment-id',
      'orderId': 'order-id',
      'branchId': 'branch-id',
      'cashierUserId': 'user-id',
      'method': 'Cash',
      'status': 'Succeeded',
      'amount': 50000,
      'transactionRef': 'CASH-TEST',
      'paidAtUtc': '2026-11-04T08:15:00Z',
    },
    'change': change,
  };
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/cash-precheck')) {
      return jsonResponse({
        'branchId': 'branch-id',
        'cashierId': 'user-id',
        'allowed': true,
        'requiresOpenShift': false,
        'shiftStatus': 'NOT_REQUIRED',
        'reasonCode': 'cashier.allowed',
      });
    }
    if (path.endsWith('/login')) return authResponse(role: role);
    if (path.endsWith('/capabilities')) {
      return supportsCash
          ? jsonResponse({
              'cashCollectionVersion': 1,
              'cashIdempotency': true,
              'cashBlocksPendingOnline': true,
            })
          : http.Response('', 404);
    }
    if (path == '/api/v1/orders/order-id') return jsonResponse(order());
    if (path.endsWith('/settlement')) {
      return jsonResponse({
        'orderId': 'order-id',
        'branchId': 'branch-id',
        'state': paid ? 'Settled' : settlementState,
        'netReceived': paid ? 50000 : 0,
      });
    }
    if (path.endsWith('/transactions/')) {
      return jsonResponse(paid ? [receipt()['payment']] : []);
    }
    if (path.endsWith('/transactions/cash')) {
      writes.add(request);
      paid = true;
      if (loseFirstResponse && writes.length == 1) return jsonResponse({}, 500);
      return jsonResponse(receipt(), writes.length == 1 ? 201 : 200);
    }
    return http.Response('', 404);
  }

  Future<MainIdentityRepository> identity() async {
    final result = repository(MockClient(handle));
    await result.login('cashier', 'test-password');
    return result;
  }
}

void main() {
  for (final reason in [
    'old backend',
    'barista',
    'paid',
    'void',
    'pending',
    'reconciliation',
  ]) {
    test('cash preparation blocks $reason without a payment write', () async {
      final api = CashApi();
      switch (reason) {
        case 'old backend':
          api.supportsCash = false;
        case 'barista':
          api.role = 'Barista';
        case 'paid':
          api.paid = true;
        case 'void':
          api.orderStatus = 'Cancelled';
        case 'pending':
          api.settlementState = 'Pending';
        case 'reconciliation':
          api.settlementState = 'ReconciliationRequired';
      }
      final cash = MainCashPaymentRepository(
        MainOperationsRepository(await api.identity()),
      );
      await expectLater(
        cash.prepare('order-id', 'branch-id'),
        throwsA(isA<AuthenticationException>()),
      );
      expect(api.writes, isEmpty);
    });
  }

  test(
    'retry uses the same confirmation body and key after an ambiguous 500',
    () async {
      final api = CashApi()..loseFirstResponse = true;
      final cash = MainCashPaymentRepository(
        MainOperationsRepository(await api.identity()),
      );
      final order = await cash.prepare('order-id', 'branch-id');
      final attempt = MainCashAttempt(
        orderId: order.id,
        branchId: 'branch-id',
        cashierId: 'user-id',
        amount: order.amount,
        tendered: 100000,
      );
      await expectLater(
        cash.record(attempt),
        throwsA(isA<AuthenticationException>()),
      );
      expect(api.writes, hasLength(1)); // no automatic mutation retry
      final receipt = await cash.record(attempt);
      expect(receipt.change, 50000);
      expect(api.writes, hasLength(2));
      expect(api.writes[0].body, api.writes[1].body);
      expect(
        api.writes[0].headers['Idempotency-Key'],
        api.writes[1].headers['Idempotency-Key'],
      );
      expect(jsonDecode(api.writes[0].body)['amountTendered'], 100000);
    },
  );

  test('receipt from another order or with wrong change is never accepted', () {
    final api = CashApi();
    final attempt = MainCashAttempt(
      orderId: 'order-id',
      branchId: 'branch-id',
      cashierId: 'user-id',
      amount: 50000,
      tendered: 100000,
    );
    expect(
      () => MainCashReceipt.fromJson(api.receipt(change: 0), attempt),
      throwsFormatException,
    );
    final wrong = api.receipt();
    (wrong['payment'] as Map<String, dynamic>)['orderId'] = 'other-order';
    expect(
      () => MainCashReceipt.fromJson(wrong, attempt),
      throwsFormatException,
    );
  });

  testWidgets(
    'cash dialog validates money and requires receipt confirmation at Android widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [360.0, 393.0, 430.0]) {
        tester.view.physicalSize = Size(width, 900);
        int? result;
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: TextButton(
                  onPressed: () async {
                    result = await showDialog<int>(
                      context: context,
                      builder: (_) => MainCashPaymentDialog(
                        order: MainOrder.fromJson(CashApi().order()),
                      ),
                    );
                  },
                  child: const Text('Thu tiền'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Thu tiền'));
        await tester.pumpAndSettle();
        FilledButton confirm() => tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Xác nhận đã nhận đủ tiền'),
        );
        expect(confirm().onPressed, isNull);
        await tester.enterText(find.byType(TextField), '40000');
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(confirm().onPressed, isNull);
        await tester.enterText(find.byType(TextField), '100000');
        await tester.pumpAndSettle();
        expect(find.text('Tiền thừa: 50.000đ'), findsOneWidget);
        await tester.tap(find.text('Xác nhận đã nhận đủ tiền'));
        await tester.pumpAndSettle();
        expect(result, 100000);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      }
    },
  );

  testWidgets(
    'ambiguous cash response offers same-key verification and never fabricates paid state',
    (tester) async {
      final api = CashApi()..loseFirstResponse = true;
      final source = MainOperationsRepository(await api.identity());
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainOrderDetailScreen(
            orderId: 'order-id',
            branchId: 'branch-id',
            repository: source,
          ),
        ),
      );
      await tester.pumpAndSettle();
      Future<void> tap(Finder finder) async {
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(
            finder,
            180,
            scrollable: find.byType(Scrollable).first,
          );
        }
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      await tap(find.widgetWithText(FilledButton, 'Thanh toán'));
      await tester.enterText(find.byType(TextField), '100000');
      await tap(find.byType(Checkbox));
      await tap(find.text('Xác nhận đã nhận đủ tiền'));
      expect(api.writes, hasLength(1));
      expect(find.text('Đã ghi nhận tiền mặt'), findsNothing);
      await tap(find.text('Kiểm tra xác nhận tiền mặt'));
      await tap(find.text('Gửi lại xác nhận'));
      expect(api.writes, hasLength(2));
      expect(
        api.writes[0].headers['Idempotency-Key'],
        api.writes[1].headers['Idempotency-Key'],
      );
      expect(find.text('In hóa đơn'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Đã ghi nhận tiền mặt'),
        180,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Đã ghi nhận tiền mặt'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
