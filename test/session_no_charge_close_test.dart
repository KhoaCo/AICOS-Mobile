import 'dart:convert';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/session_no_charge_close.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_session_bill_repository.dart';
import 'package:aicos_mobile/widgets/billing/no_charge_close_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'table_transfer_split_test.dart' show identity;

// MockClient doubles only: not a device or Gateway test.
class NoChargeApi {
  int readStatus = 200;
  List<String> reasons = [];
  String session = 'session-1';
  final writes = <http.Request>[];
  final reads = <http.Request>[];

  Map<String, dynamic> view() => {
    'sessionId': session,
    'branchId': 'branch-id',
    'tableCode': 'S01',
    'eligible': reasons.isEmpty,
    'reasons': reasons,
  };

  Future<http.Response> handle(http.Request request) async {
    if (request.method == 'GET') {
      reads.add(request);
      return jsonResponse(readStatus == 200 ? view() : {}, readStatus);
    }
    writes.add(request);
    return http.Response('', 204);
  }

  Future<MainOperationsRepository> operations() async =>
      MainOperationsRepository(await identity(handle));
}

void main() {
  const path = '/api/v1/orders/qr/sessions/session-1/no-charge-close';

  test(
    'eligible verdict closes with the reason and creates no payment',
    () async {
      final api = NoChargeApi();
      final operations = await api.operations();
      final view = await operations.noChargeClose('session-1', 'branch-id');
      expect(view!.eligible, isTrue);
      await operations.closeNoCharge(
        'session-1',
        'branch-id',
        '  Khách đổi ý  ',
      );
      expect(api.writes, hasLength(1));
      expect(api.writes.single.method, 'POST');
      expect(api.writes.single.url.path, path);
      expect(jsonDecode(api.writes.single.body), {'reason': 'Khách đổi ý'});
      expect(api.writes.single.url.path, isNot(contains('/payments')));
    },
  );

  test('feature off (503) reads as unavailable and never posts', () async {
    final api = NoChargeApi()..readStatus = 503;
    final operations = await api.operations();
    expect(await operations.noChargeClose('session-1', 'branch-id'), isNull);
    await expectLater(
      operations.closeNoCharge('session-1', 'branch-id', 'Khách đổi ý'),
      throwsA(isA<AuthenticationException>()),
    );
    expect(api.writes, isEmpty);
  });

  test(
    'a live round, pending cancellation or money blocks with a clear message',
    () async {
      for (final entry in {
        'session.has_live_orders': 'Còn đơn chưa hủy',
        'order.cancel_pending': 'chờ Bar',
        'billing.bill_exists': 'thu tiền',
        'payments.unavailable': 'thanh toán',
      }.entries) {
        final api = NoChargeApi()..reasons = [entry.key];
        final operations = await api.operations();
        await expectLater(
          operations.closeNoCharge('session-1', 'branch-id', 'Khách đổi ý'),
          throwsA(
            isA<AuthenticationException>().having(
              (e) => e.message,
              'message',
              contains(entry.value),
            ),
          ),
        );
        expect(api.writes, isEmpty, reason: entry.key);
      }
    },
  );

  test(
    'a reason shorter than five or longer than 250 characters sends nothing',
    () async {
      final api = NoChargeApi();
      final operations = await api.operations();
      for (final reason in ['abc', '   ', 'x' * 251]) {
        await expectLater(
          operations.closeNoCharge('session-1', 'branch-id', reason),
          throwsA(isA<AuthenticationException>()),
        );
      }
      expect(api.writes, isEmpty);
      expect(api.reads, isEmpty);
    },
  );

  test(
    'a verdict for another session or a contradictory verdict is rejected',
    () async {
      final other = NoChargeApi()..session = 'session-2';
      await expectLater(
        (await other.operations()).noChargeClose('session-1', 'branch-id'),
        throwsFormatException,
      );
      expect(
        () => SessionNoChargeClose.fromJson({
          'sessionId': 's',
          'branchId': 'b',
          'tableCode': 'S01',
          'eligible': true,
          'reasons': ['session.has_live_orders'],
        }),
        throwsFormatException,
      );
    },
  );

  Future<MainSessionBillRepository> billRepo(NoChargeApi api) async =>
      MainSessionBillRepository(
        await api.operations(),
        'session-1',
        'branch-id',
      );

  Future<void> pumpCard(
    WidgetTester tester,
    MainSessionBillRepository repo,
    VoidCallback onClosed,
  ) async {
    await tester.binding.setSurfaceSize(const Size(360, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: NoChargeCloseCard(payments: repo, onClosed: onClosed),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('card is hidden unless hệ thống says the session is eligible', (
    tester,
  ) async {
    for (final configure in <void Function(NoChargeApi)>[
      (api) => api.reasons = ['session.has_live_orders'],
      (api) => api.readStatus = 503,
    ]) {
      final api = NoChargeApi();
      configure(api);
      await pumpCard(tester, await billRepo(api), () {});
      expect(find.text('Đóng phiên không thu tiền'), findsNothing);
      expect(find.byType(FilledButton), findsNothing);
    }
  });

  testWidgets('quick reason and confirmation close the session once', (
    tester,
  ) async {
    final api = NoChargeApi();
    var closed = 0;
    await pumpCard(tester, await billRepo(api), () => closed++);
    expect(find.text('Phiên S01 không còn khoản phải thu'), findsOneWidget);
    await tester.tap(find.text('Đóng phiên không thu tiền'));
    await tester.pumpAndSettle();
    expect(find.text('Đóng phiên không thu tiền?'), findsOneWidget);
    // Confirm stays disabled until a reason of at least five characters exists.
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Xác nhận đóng'),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('Khách đổi ý'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận đóng'));
    await tester.pumpAndSettle();
    expect(api.writes, hasLength(1));
    expect(jsonDecode(api.writes.single.body), {'reason': 'Khách đổi ý'});
    expect(closed, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('going back from the dialog sends nothing', (tester) async {
    final api = NoChargeApi();
    var closed = 0;
    await pumpCard(tester, await billRepo(api), () => closed++);
    await tester.tap(find.text('Đóng phiên không thu tiền'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(api.writes, isEmpty);
    expect(closed, 0);
    expect(find.text('Đóng phiên không thu tiền'), findsOneWidget);
  });
}
