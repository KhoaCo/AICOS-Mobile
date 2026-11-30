import 'dart:async';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/main_cash_payment.dart';
import 'package:aicos_mobile/models/main_identity.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_cash_payment_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_table_detail_repository.dart';
import 'package:aicos_mobile/screens/main_table_detail_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/table_detail/main_table_serve_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart'
    show repository, authResponse, userJson;

class TableApi {
  Map<String, dynamic> precheck = {
    'branchId': 'branch-id',
    'cashierId': 'user-id',
    'allowed': true,
    'requiresOpenShift': false,
    'shiftStatus': 'NOT_REQUIRED',
    'reasonCode': 'cashier.allowed',
  };
  String session = 'session-1', status = 'Ready', mode = 'WholeOrder';
  String? wrongBillSession;
  String role = 'Cashier';
  bool delivered = false, paid = false, failDeliveryResponse = false;
  bool missingTotals = false;
  List<Map<String, dynamic>> additionalRounds = [];
  int total = 20000;
  final writes = <String>[];
  Map<String, dynamic> order() => {
    ...mainOrder(),
    'status': status,
    'fulfillmentMode': mode,
    'paymentStatus': paid ? 'Paid' : 'Unpaid',
    'deliveredAtUtc': delivered ? '2026-11-13T07:30:00Z' : null,
    'note': 'Số khách thông báo: 8',
  };
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/cash-precheck')) return jsonResponse(precheck);
    if (path.endsWith('/login')) return authResponse(role: role);
    if (request.method == 'POST') {
      writes.add(path);
      if (path.endsWith('/deliver')) {
        delivered = true;
        return failDeliveryResponse
            ? jsonResponse({}, 500)
            : jsonResponse(order());
      }
      throw StateError('Unexpected mutation $path');
    }
    if (path.contains('/dining-tables/')) {
      return jsonResponse(diningTable(status: 'Occupied'));
    }
    if (path.endsWith('/sessions')) {
      return jsonResponse([
        {
          'id': session,
          'tableId': 'table-1',
          'tableCode': 'S01',
          'openedAtUtc': '2026-11-13T07:00:00Z',
          'due': paid ? 0 : 20000,
        },
      ]);
    }
    if (path.endsWith('/bill')) {
      return jsonResponse({
        'sessionId': wrongBillSession ?? session,
        'total': missingTotals ? null : total,
        'paid': missingTotals
            ? null
            : paid
            ? total
            : 0,
        'due': missingTotals
            ? null
            : paid
            ? 0
            : total,
        'orders': [
          {...order(), 'orderId': 'order-1'},
          ...additionalRounds,
        ],
      });
    }
    if (path.endsWith('/display-names')) {
      return jsonResponse([
        {'id': 'user-id', 'fullName': 'Thùy Linh'},
      ]);
    }
    if (path == '/api/v1/orders/order-1') return jsonResponse(order());
    if (path.endsWith('/capabilities')) {
      return jsonResponse({
        'cashCollectionVersion': 1,
        'cashIdempotency': true,
        'cashBlocksPendingOnline': true,
      });
    }
    throw StateError('Unexpected read $path');
  }

  Future<MainTableDetailRepository> details() async {
    final identity = repository(MockClient(handle));
    await identity.login('cashier', 'test');
    return MainTableDetailRepository(
      MainOperationsRepository(identity),
      MainDiningTable.fromJson(diningTable(status: 'Occupied')),
    );
  }
}

void main() {
  test('missing official totals never become zero or a local sum', () async {
    final api = TableApi()..missingTotals = true;
    final details = await api.details();
    addTearDown(details.dispose);
    await details.refresh();
    expect(details.table.orders, isNotEmpty);
    expect(details.total, isNull);
    expect(details.paid, isNull);
    expect(details.due, isNull);
  });

  test(
    'multiple rounds keep server session totals instead of summing local cards',
    () async {
      final api = TableApi()..total = 45000;
      api.additionalRounds = [
        {
          ...mainOrder(),
          'orderId': 'order-2',
          'orderCode': 'BK-002',
          'finalAmount': 17000,
        },
      ];
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      expect(details.table.orders, hasLength(2));
      expect(details.total, 45000);
      expect(details.due, 45000);
      expect(details.paid, 0);
      expect(api.writes, isEmpty);
    },
  );

  test(
    'subtotal and discount are derived only when the lines add up to the server total',
    () async {
      final api = TableApi()..total = 37000;
      api.additionalRounds = [
        {
          ...mainOrder(),
          'orderId': 'order-2',
          'orderCode': 'BK-002',
          'finalAmount': 17000,
        },
      ];
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      expect(details.subtotal, isNotNull);
      expect(details.discount, isNotNull);
      expect(details.subtotal! - details.discount!, details.total);
      expect(details.subtotal, 40000);
      expect(details.discount, 3000);
      final missing = TableApi()..missingTotals = true;
      final none = await missing.details();
      addTearDown(none.dispose);
      await none.refresh();
      expect(none.subtotal, isNull);
      expect(none.discount, isNull);
    },
  );
  testWidgets(
    'double serve confirmation stays locked until the response arrives',
    (tester) async {
      final response = Completer<void>();
      var requests = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MainTableServeButton(
              orderCode: 'BK-001',
              onConfirm: () async {
                requests++;
                await response.future;
              },
            ),
          ),
        ),
      );
      final action = tester
          .widget<OutlinedButton>(find.byType(OutlinedButton))
          .onPressed!;
      action();
      action();
      await tester.pumpAndSettle();
      expect(find.text('Xác nhận đã phục vụ?'), findsOneWidget);
      await tester.tap(find.text('Đã phục vụ'));
      await tester.pumpAndSettle();
      expect(requests, 1);
      expect(
        tester.widget<OutlinedButton>(find.byType(OutlinedButton)).onPressed,
        isNull,
      );
      response.complete();
      await tester.pumpAndSettle();
      expect(find.text('Đã xác nhận phục vụ.'), findsOneWidget);
    },
  );

  testWidgets('table detail fits enlarged text at 360px', (tester) async {
    tester.view.physicalSize = const Size(360, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final seed = await TableApi().details();
    addTearDown(seed.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(1.4)),
          child: child!,
        ),
        home: MainTableDetailScreen(
          table: seed.diningTable,
          repository: seed.source,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('8 người'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  test(
    'permissions union uses trusted known roles without granting management',
    () {
      final user = MainIdentity.fromJson({
        ...userJson(),
        'roles': ['Cashier', 'Barista'],
      });
      expect(user.canOperateCounter, isTrue);
      expect(user.canPrepare, isTrue);
      expect(user.hasRole('BrandAdmin'), isFalse);
      final server = MainIdentity.fromJson({
        ...userJson(role: 'SERVER'),
        'roles': ['unknown'],
      });
      expect(server.canOperateCounter, isFalse);
      expect(server.isSupportedStaff, isFalse);
    },
  );

  test(
    'no per-order cash is offered for dine-in, takeaway keeps supported flow',
    () {
      expect(MainOrder.fromJson(mainOrder()).canCollectCash, isFalse);
      expect(
        MainOrder.fromJson({...mainOrder(), 'type': 'Takeaway'}).canCollectCash,
        isTrue,
      );
    },
  );

  test(
    'cash prepare and retry both refuse a dine-in order without POST',
    () async {
      final api = TableApi();
      final details = await api.details();
      addTearDown(details.dispose);
      final cash = MainCashPaymentRepository(details.source);
      await expectLater(
        cash.prepare('order-1', 'branch-id'),
        throwsA(isA<AuthenticationException>()),
      );
      await expectLater(
        cash.record(
          MainCashAttempt(
            orderId: 'order-1',
            branchId: 'branch-id',
            cashierId: 'user-id',
            amount: 20000,
            tendered: 20000,
          ),
        ),
        throwsA(isA<AuthenticationException>()),
      );
      expect(api.writes, isEmpty);
    },
  );

  for (final status in ['Preparing', 'Ready', 'Completed']) {
    test('$status never fabricates individual served statuses', () async {
      final api = TableApi()..status = status;
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      expect(details.sessionVerified, isTrue);
      expect(details.table.orders.single.items.single.statusKnown, isFalse);
      expect(details.table.orders.single.servingLabel, isNot('Đã phục vụ'));
      expect(details.table.orders.single.orderedBy, 'Thu ngân thử nghiệm');
      expect(details.table.guestCount, 8);
    });
  }

  test(
    'serving an unpaid ready whole order refreshes authoritative delivery',
    () async {
      final api = TableApi();
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      await details.serveRound('BK-001');
      expect(api.paid, isFalse);
      expect(details.table.orders.single.servingLabel, 'Đã phục vụ');
      expect(details.table.orders.single.items.single.statusKnown, isTrue);
      await details.serveRound('BK-001');
      expect(api.writes, ['/api/v1/orders/order-1/deliver']);
    },
  );

  for (final reason in [
    'not ready',
    'session changed',
    'cup workflow',
    'no permission',
  ]) {
    test('serve guard rejects $reason without a mutation', () async {
      final api = TableApi();
      if (reason == 'no permission') api.role = 'Barista';
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      if (reason == 'not ready') api.status = 'Preparing';
      if (reason == 'session changed') api.session = 'other-session';
      if (reason == 'cup workflow') api.mode = 'CupV1';
      await expectLater(
        details.serveRound('BK-001'),
        throwsA(isA<AuthenticationException>()),
      );
      expect(api.writes, isEmpty);
    });
  }

  test(
    'lost delivery response refreshes real effect and retry does not blindly POST',
    () async {
      final api = TableApi()..failDeliveryResponse = true;
      final details = await api.details();
      addTearDown(details.dispose);
      await details.refresh();
      await expectLater(
        details.serveRound('BK-001'),
        throwsA(isA<AuthenticationException>()),
      );
      expect(details.table.orders.single.servingLabel, 'Đã phục vụ');
      await details.serveRound('BK-001');
      expect(api.writes, hasLength(1));
    },
  );

  test('wrong session bill cannot be used as the current session', () async {
    final api = TableApi()..wrongBillSession = 'foreign-session';
    final details = await api.details();
    addTearDown(details.dispose);
    await details.refresh();
    expect(details.loadError, isNotNull);
    expect(details.sessionVerified, isFalse);
    expect(details.table.orders, isEmpty);
  });

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('table session layout, read-only bill and collapse at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final api = TableApi()..paid = true;
      final details = await api.details();
      // The screen owns its repository adapter; this seed adapter only supplies identity/source.
      addTearDown(details.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainTableDetailScreen(
            table: details.diningTable,
            repository: details.source,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Phiên bàn: session-1'), findsOneWidget);
      expect(find.text('8 người'), findsOneWidget);
      expect(find.text('Tiến trình phiên bàn'), findsOneWidget);
      expect(find.text('Gọi thêm món'), findsOneWidget);
      final toggle = find.byTooltip('Thu gọn lượt 1');
      await tester.ensureVisible(toggle);
      await tester.pumpAndSettle();
      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.text('Cà phê thử nghiệm'), findsNothing);
      await tester.tap(find.byTooltip('Mở rộng lượt 1'));
      await tester.pumpAndSettle();
      expect(find.text('Cà phê thử nghiệm'), findsOneWidget);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Xem hóa đơn'));
      await tester.pumpAndSettle();
      expect(find.text('Thanh toán QR'), findsNothing);
      final payment = tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Thanh toán').last,
      );
      expect(payment.onPressed, isNull);
      expect(find.text('Kết thúc phiên phục vụ'), findsNothing);
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
