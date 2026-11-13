import 'dart:async';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/main_settlement.dart';
import 'package:aicos_mobile/models/session_bill_view.dart';
import 'package:aicos_mobile/models/session_payment_review.dart';
import 'package:aicos_mobile/repositories/main_session_payment_review_repository.dart';
import 'package:aicos_mobile/screens/session_bill_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/session_payment_review_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart';
import 'main_table_session_upgrade_test.dart' show TableApi;
import 'session_bill_detail_screen_test.dart' show BillSource, billTable;

Map<String, dynamic> settlement(String id, {String state = 'Pending'}) => {
  'orderId': id,
  'branchId': 'branch-id',
  'state': state,
  'netReceived': 20000,
  'hasPendingPayments': state == 'Pending',
  'hasUnresolvedRefunds': false,
  'advisoryOnly': true,
};

class ReviewApi extends TableApi {
  String state = 'Pending';
  int responseStatus = 200, active = 0, peak = 0;
  bool wrongBranch = false;
  bool closeContract = false, wrongSession = false;
  VoidCallback? onSettlement;
  final reads = <String>[];
  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.endsWith('/close-eligibility') && closeContract) {
      expect(request.method, 'GET');
      return jsonResponse({
        'sessionId': wrongSession ? 'other-session' : 'session-1',
        'branchId': 'branch-id',
        'canClose': false,
        'reasons': ['qr.session_unserved', 'qr.session_verification_required'],
        'advisoryOnly': true,
      });
    }
    if (request.url.path.endsWith('/settlement')) {
      expect(request.method, 'GET');
      reads.add(request.url.path);
      active++;
      if (active > peak) peak = active;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      active--;
      onSettlement?.call();
      final id = request.url.pathSegments[request.url.pathSegments.length - 2];
      return jsonResponse({
        ...settlement(id, state: state),
        if (wrongBranch) 'branchId': 'different-branch',
      }, responseStatus);
    }
    return super.handle(request);
  }
}

void main() {
  test(
    'review accepts scoped close reasons but performs no close mutation',
    () async {
      final api = ReviewApi()..closeContract = true;
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      final review = await MainSessionPaymentReviewRepository(details).load();
      expect(
        review.closeEligibility?.labels,
        contains('Còn món chưa có xác nhận phục vụ.'),
      );
      expect(api.writes, isEmpty);
    },
  );

  test('mismatched close eligibility remains unknown', () async {
    final api = ReviewApi()
      ..closeContract = true
      ..wrongSession = true;
    final details = await api.details();
    addTearDown(details.dispose);
    await details.refresh();
    final review = await MainSessionPaymentReviewRepository(details).load();
    expect(review.closeEligibility, isNull);
    expect(api.writes, isEmpty);
  });
  test(
    'multiple order review is bounded and reads actual Pending without mutations',
    () async {
      final api = ReviewApi();
      api.additionalRounds = [
        for (var i = 2; i <= 7; i++)
          {...api.order(), 'orderId': 'order-$i', 'orderCode': 'OD-$i'},
      ];
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      final review = await MainSessionPaymentReviewRepository(details).load();
      expect(review.lines, hasLength(7));
      expect(review.pending, isTrue);
      expect(review.incomplete, isFalse);
      expect(api.peak, 3);
      expect(api.reads.toSet(), hasLength(7));
      expect(api.writes, isEmpty);
    },
  );

  for (final status in [403, 404, 503]) {
    test(
      'settlement HTTP $status remains unknown instead of settled/unpaid',
      () async {
        final api = ReviewApi()..responseStatus = status;
        final details = await api.details();
        addTearDown(details.dispose);
        await details.refresh();
        final review = await MainSessionPaymentReviewRepository(details).load();
        expect(review.incomplete, isTrue);
        expect(review.lines.single.settlement, isNull);
        expect(api.writes, isEmpty);
      },
    );
  }

  test('branch mismatch is not accepted as a payment result', () async {
    final api = ReviewApi()..wrongBranch = true;
    final details = await api.details();
    addTearDown(details.dispose);
    await details.refresh();
    final review = await MainSessionPaymentReviewRepository(details).load();
    expect(review.incomplete, isTrue);
    expect(review.lines.single.settlement, isNull);
  });

  test(
    'expired JWT is rethrown rather than hidden as optional review data',
    () async {
      final api = ReviewApi()..responseStatus = 401;
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      await expectLater(
        MainSessionPaymentReviewRepository(details).load(),
        throwsA(isA<SessionExpiredException>()),
      );
    },
  );

  test('session replacement during review invalidates the result', () async {
    final api = ReviewApi();
    final details = await api.details();
    addTearDown(details.dispose);
    await details.refresh();
    api.onSettlement = () => api.session = 'replacement-session';
    await expectLater(
      MainSessionPaymentReviewRepository(details).load(),
      throwsA(isA<AuthenticationException>()),
    );
    expect(api.writes, isEmpty);
  });

  test('an additional order during review requires a new review', () async {
    final api = ReviewApi();
    final details = await api.details();
    addTearDown(details.dispose);
    await details.refresh();
    api.onSettlement = () => api.additionalRounds = [
      {...api.order(), 'orderId': 'order-2', 'orderCode': 'OD-2'},
    ];
    await expectLater(
      MainSessionPaymentReviewRepository(details).load(),
      throwsA(isA<AuthenticationException>()),
    );
  });

  test('barista cannot initiate cashier review', () async {
    final api = ReviewApi()..role = 'Barista';
    final details = await api.details();
    addTearDown(details.dispose);
    await details.refresh();
    await expectLater(
      MainSessionPaymentReviewRepository(details).load(),
      throwsA(isA<AuthenticationException>()),
    );
    expect(api.reads, isEmpty);
  });

  testWidgets(
    'review button is single-flight and pending does not enable payment',
    (tester) async {
      final source = BillSource(billTable());
      addTearDown(source.dispose);
      final pending = Completer<SessionPaymentReview>();
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: SessionBillDetailScreen(
            repository: source,
            canManageBill: true,
            amountsBuilder: (_) => const SessionBillAmounts(total: 20000),
            onReviewPayments: () {
              calls++;
              return pending.future;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final button = find.widgetWithText(OutlinedButton, 'Kiểm tra giao dịch');
      final action = tester.widget<OutlinedButton>(button).onPressed!;
      action();
      action();
      await tester.pump();
      expect(calls, 1);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Đang kiểm tra…'),
            )
            .onPressed,
        isNull,
      );
      pending.complete(
        SessionPaymentReview(
          scope: sessionPaymentReviewScope(source.table),
          lines: [
            SessionPaymentReviewLine(
              orderCode: 'OD-1',
              settlement: MainSettlement.fromJson(settlement('order-1')),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Có giao dịch đang chờ xác minh'),
        findsOneWidget,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Thanh toán'),
            )
            .onPressed,
        isNull,
      );
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'In hóa đơn'),
            )
            .onPressed,
        isNull,
      );
      source.value = source.value.copyWith(
        orders: [
          source.value.orders.first.copyWith(amount: 150000),
          source.value.orders.last,
        ],
      );
      await source.refresh();
      await tester.pumpAndSettle();
      expect(
        find.text('Các lượt gọi món đã thay đổi. Cần kiểm tra lại.'),
        findsOneWidget,
      );
      expect(
        find.textContaining('Có giao dịch đang chờ xác minh'),
        findsNothing,
      );
      await tester.pumpWidget(const SizedBox());
    },
  );

  testWidgets('settled advisory snapshot never labels a Bill paid', (
    tester,
  ) async {
    final table = billTable();
    final review = SessionPaymentReview(
      scope: sessionPaymentReviewScope(table),
      lines: [
        SessionPaymentReviewLine(
          orderCode: 'OD-1',
          settlement: MainSettlement.fromJson(
            settlement('order-1', state: 'Settled'),
          ),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SessionPaymentReviewPanel(onCheck: () {}, review: review),
        ),
      ),
    );
    expect(find.textContaining('Số liệu thanh toán đã khớp'), findsOneWidget);
    expect(find.text('ĐÃ THANH TOÁN'), findsNothing);
    expect(find.textContaining('chưa xác nhận hóa đơn'), findsOneWidget);
  });
}
