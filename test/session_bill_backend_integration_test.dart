import 'dart:async';
import 'dart:convert';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/session_backend_bill.dart';
import 'package:aicos_mobile/repositories/main_session_bill_repository.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/screens/bill_payment_screen.dart';
import 'package:aicos_mobile/services/session_paid_invoice_document.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/cash_collection_form.dart';
import 'package:aicos_mobile/widgets/billing/payment_method_sheet.dart'
    show PaymentMethod;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart';
import 'main_table_session_upgrade_test.dart' show TableApi;
import 'session_bill_detail_screen_test.dart' show BillSource, billTable;

Map<String, dynamic> backendBill({
  String status = 'DRAFT',
  String? paymentStatus,
}) {
  final table = billTable();
  return {
    'id': 'bill-1',
    'sessionId': 'session-1',
    'branchId': 'branch-id',
    'status': status,
    'version': status == 'DRAFT' ? 0 : 1,
    'fingerprint': 'a' * 64,
    'needsReconciliation': false,
    'orderingAcknowledged': status == 'PAID' || status == 'CLOSED',
    'providerIsTest': false,
    'qrAvailable': true,
    'payment': paymentStatus == null
        ? null
        : {
            'id': 'payment-1',
            'method': paymentStatus == 'PENDING' ? 'QR' : 'Cash',
            'status': paymentStatus,
            'transactionRef': 'BILL-reference',
            'checkoutUrl': paymentStatus == 'PENDING'
                ? '/sandbox/mock/reference'
                : null,
            'amount': 235000,
            'paidAtUtc': paymentStatus == 'SUCCEEDED'
                ? '2026-11-13T07:00:00Z'
                : null,
          },
    'quote': {
      'sessionId': 'session-1',
      'branchId': 'branch-id',
      'tableCode': 'S02',
      'fingerprint': 'a' * 64,
      'subtotal': 235000,
      'discount': 0,
      'tax': 0,
      'serviceFee': 0,
      'total': 235000,
      'orders': [
        for (final round in table.orders)
          {'orderCode': round.code, 'amount': round.amount},
      ],
      'lines': [
        for (final round in table.orders)
          for (final item in round.items)
            {
              'orderCode': round.code,
              'name': item.name,
              'quantity': item.quantity,
              'unitPrice': item.unitPrice,
              'total': item.totalPrice,
              'options': item.options,
              'note': item.note,
            },
      ],
    },
  };
}

class SessionBillApi extends TableApi {
  Map<String, dynamic> current = backendBill();
  final commands = <({String path, String? key, String body})>[];
  int failures = 0;
  bool commitThenLose = false, closeAllowed = false, orderingClosed = false;
  bool paymentsSealedOnly = false;
  int billStatus = 200;
  String? billErrorCode;
  Completer<void>? delay;
  @override
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/close-eligibility')) {
      return jsonResponse({
        'sessionId': 'session-1',
        'branchId': 'branch-id',
        'canClose': closeAllowed,
        'reasons': closeAllowed ? [] : ['qr.session_unserved'],
      });
    }
    if (path == '/api/v1/orders/qr/sessions/session-1/close') {
      commands.add((
        path: path,
        key: request.headers['Idempotency-Key'],
        body: request.body,
      ));
      if (!closeAllowed) {
        return jsonResponse({'code': 'qr.session_unserved'}, 409);
      }
      current = backendBill(status: 'CLOSED', paymentStatus: 'SUCCEEDED');
      orderingClosed = !paymentsSealedOnly;
      return http.Response('', 204);
    }
    if (path == '/api/v1/orders/qr/sessions/session-1/bill' && orderingClosed) {
      return jsonResponse({'sessionId': 'session-1', 'status': 'Closed'});
    }
    if (path.startsWith('/api/v1/payments/bills')) {
      if (request.method == 'GET') {
        return jsonResponse(
          billErrorCode == null ? current : {'errorCode': billErrorCode},
          billStatus,
        );
      }
      commands.add((
        path: path,
        key: request.headers['Idempotency-Key'],
        body: request.body,
      ));
      final qr = path.endsWith('/qr');
      if (commitThenLose) {
        current = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
      }
      if (failures-- > 0) {
        throw http.ClientException('Controlled lost response');
      }
      if (delay != null) await delay!.future;
      current = backendBill(
        status: qr ? 'UNPAID' : 'PAID',
        paymentStatus: qr ? 'PENDING' : 'SUCCEEDED',
      );
      return jsonResponse(current);
    }
    return super.handle(request);
  }

  Future<MainSessionBillRepository> billRepository() async {
    final details = await this.details();
    final result = MainSessionBillRepository(
      details.source,
      'session-1',
      'branch-id',
    );
    details.dispose();
    return result;
  }
}

void main() {
  for (final entry in {
    'billing.legacy_payment': 'Có giao dịch hoặc đơn cũ cần đối soát',
    'billing.stale': 'Nội dung hóa đơn đã thay đổi',
  }.entries) {
    testWidgets('Bill conflict ${entry.key} explains cause without Cash form', (
      tester,
    ) async {
      final api = SessionBillApi()
        ..billStatus = 409
        ..billErrorCode = entry.key;
      final payments = await api.billRepository();
      final details = BillSource(billTable());
      addTearDown(payments.dispose);
      addTearDown(details.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SessionBillDetailScreen(
            repository: details,
            payments: payments,
            canManageBill: true,
            paymentRequested: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining(entry.value), findsWidgets);
      expect(find.byType(CashCollectionForm), findsNothing);
      expect(find.byType(BillPaymentScreen), findsNothing);
      expect(payments.bill, isNull);
      expect(api.commands, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }

  test(
    'review-required quote blocks collection and malformed flag fails closed',
    () {
      final data = backendBill();
      expect(SessionBackendBill.fromJson(data).canCollect, isTrue);
      (data['quote'] as Map)['manualDiscountReviewRequired'] = true;
      expect(SessionBackendBill.fromJson(data).canCollect, isFalse);
      (data['quote'] as Map)['manualDiscountReviewRequired'] = 'true';
      expect(() => SessionBackendBill.fromJson(data), throwsFormatException);
    },
  );

  testWidgets(
    'unreviewed discount never opens cash form from table payment intent',
    (tester) async {
      final api = SessionBillApi();
      (api.current['quote'] as Map)['manualDiscountReviewRequired'] = true;
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SessionBillDetailScreen(
            repository: source,
            payments: repo,
            canManageBill: true,
            paymentRequested: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(CashCollectionForm), findsNothing);
      expect(find.byType(BillPaymentScreen), findsNothing);
      expect(
        find.textContaining('Bill đã đổi món. Kiểm tra và lưu lại giảm giá'),
        findsOneWidget,
      );
      expect(find.text('Kiểm tra giảm giá'), findsOneWidget);
      expect(api.commands, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  for (final status in [200, 503]) {
    testWidgets(
      'table payment intent uses shared checkout only after verified Bill $status',
      (tester) async {
        final api = SessionBillApi()..billStatus = status;
        final payments = await api.billRepository();
        final details = BillSource(billTable());
        addTearDown(payments.dispose);
        addTearDown(details.dispose);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: SessionBillDetailScreen(
              repository: details,
              payments: payments,
              canManageBill: true,
              paymentRequested: true,
            ),
          ),
        );
        await tester.pumpAndSettle();
        if (status == 200) {
          expect(find.byType(BillPaymentScreen), findsOneWidget);
          expect(find.byType(CashCollectionForm), findsOneWidget);
          expect(find.byType(SegmentedButton<PaymentMethod>), findsNothing);
        } else {
          expect(find.byType(BillPaymentScreen), findsNothing);
          expect(
            find.text('Hệ thống chưa mở thanh toán theo hóa đơn phiên bàn.'),
            findsOneWidget,
          );
        }
        expect(api.commands, isEmpty);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
  test(
    'PAID without receipt, wrong scope and inconsistent totals are not trusted',
    () {
      final paid = backendBill(status: 'PAID');
      expect(() => SessionBackendBill.fromJson(paid), throwsFormatException);
      final wrong = backendBill()..['branchId'] = 'other';
      expect(() => SessionBackendBill.fromJson(wrong), throwsFormatException);
      final amounts = backendBill();
      (amounts['quote'] as Map)['total'] = 1;
      expect(() => SessionBackendBill.fromJson(amounts), throwsFormatException);
    },
  );

  test(
    'Cash response is authoritative and requires explicit received confirmation',
    () async {
      final api = SessionBillApi();
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      await expectLater(
        repo.collectCash(235000, false),
        throwsA(isA<AuthenticationException>()),
      );
      expect(api.commands, isEmpty);
      await repo.collectCash(250000, true);
      expect(repo.bill!.paid, isTrue);
      expect(jsonDecode(api.commands.single.body)['amountTendered'], 250000);
      await expectLater(
        repo.collectCash(250000, true),
        throwsA(isA<AuthenticationException>()),
      );
      expect(api.commands, hasLength(1));
    },
  );

  test(
    'lost response retries the exact same key/body without fabricating PAID',
    () async {
      final api = SessionBillApi()..failures = 1;
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      await expectLater(
        repo.collectCash(235000, true),
        throwsA(isA<AuthenticationException>()),
      );
      expect(repo.bill, isNull);
      expect(repo.hasUncertainRequest, isTrue);
      await repo.retryUncertain();
      expect(api.commands, hasLength(2));
      expect(api.commands[0].key, api.commands[1].key);
      expect(api.commands[0].body, api.commands[1].body);
      expect(repo.bill!.paid, isTrue);
    },
  );

  test(
    'GET recovers committed cash after timeout without another POST',
    () async {
      final api = SessionBillApi()
        ..failures = 1
        ..commitThenLose = true;
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      await expectLater(
        repo.collectCash(235000, true),
        throwsA(isA<AuthenticationException>()),
      );
      await repo.refresh();
      expect(repo.bill!.paid, isTrue);
      expect(repo.hasUncertainRequest, isFalse);
      expect(api.commands, hasLength(1));
    },
  );

  test('QR stays pending until a later hệ thống GET confirms payment', () async {
    final api = SessionBillApi();
    final repo = await api.billRepository();
    addTearDown(repo.dispose);
    await repo.refresh();
    await repo.createQr();
    expect(repo.bill!.pending, isTrue);
    expect(repo.bill!.paid, isFalse);
    await expectLater(
      repo.collectCash(235000, true),
      throwsA(isA<AuthenticationException>()),
    );
    await repo.refresh();
    expect(repo.bill!.paid, isFalse);
    api.current = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
    await repo.refresh();
    expect(repo.bill!.paid, isTrue);
    expect(api.commands, hasLength(1));
  });

  test('double submit is single-flight', () async {
    final api = SessionBillApi()..delay = Completer<void>();
    final repo = await api.billRepository();
    addTearDown(repo.dispose);
    await repo.refresh();
    final first = repo.collectCash(235000, true);
    await expectLater(
      repo.collectCash(235000, true),
      throwsA(isA<AuthenticationException>()),
    );
    api.delay!.complete();
    await first;
    expect(api.commands, hasLength(1));
  });

  test('safe close requires eligibility and confirms both services', () async {
    final api = SessionBillApi()
      ..current = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
    final repo = await api.billRepository();
    addTearDown(repo.dispose);
    await repo.refresh();
    await expectLater(repo.close(), throwsA(isA<AuthenticationException>()));
    expect(api.commands, isEmpty);
    api.closeAllowed = true;
    await repo.close();
    expect(repo.closedConfirmed, isTrue);
    expect(repo.bill!.status, 'CLOSED');
    expect(api.commands.single.path, endsWith('/close'));
  });

  test(
    'Payments seal without Ordering commit is not a confirmed close',
    () async {
      final api = SessionBillApi()
        ..current = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED')
        ..closeAllowed = true
        ..paymentsSealedOnly = true;
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      await expectLater(repo.close(), throwsA(isA<AuthenticationException>()));
      expect(repo.closedConfirmed, isFalse);
    },
  );

  test(
    'invoice GET can repeat without collecting and printed HTML has no debt',
    () async {
      final api = SessionBillApi()
        ..current = backendBill(status: 'PAID', paymentStatus: 'SUCCEEDED');
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      final invoice = await repo.invoice();
      await repo.invoice();
      final html = SessionPaidInvoiceDocument(invoice).html;
      expect(html, contains('HÓA ĐƠN THANH TOÁN'));
      expect(html, contains('235.000đ'));
      expect(html, isNot(contains('Còn phải thu')));
      expect(api.commands, isEmpty);
    },
  );

  test(
    'missing schema/feature remains unavailable instead of a payable mock bill',
    () async {
      final api = SessionBillApi()..billStatus = 503;
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      await repo.refresh();
      expect(repo.bill, isNull);
      expect(repo.unavailable, isTrue);
      await expectLater(
        repo.createQr(),
        throwsA(isA<AuthenticationException>()),
      );
      expect(api.commands, isEmpty);
    },
  );

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('Cash dialog and Bill $width fit without overflow', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(Size(width, 850));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final api = SessionBillApi();
      final repo = await api.billRepository();
      addTearDown(repo.dispose);
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SessionBillDetailScreen(
            repository: source,
            payments: repo,
            canManageBill: true,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thanh toán').last);
      await tester.pumpAndSettle();
      expect(find.byType(CashCollectionForm), findsOneWidget);
      await tester.enterText(find.byType(TextField), '250000');
      await tester.ensureVisible(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Xác nhận đã nhận đủ tiền'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận đã nhận đủ tiền'));
      await tester.pumpAndSettle();
      expect(repo.bill!.paid, isTrue);
      expect(api.commands, hasLength(1));
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
