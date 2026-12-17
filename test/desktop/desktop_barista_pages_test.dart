import 'dart:convert';

import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_kds_controller.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/desktop/main_kds_source.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../main_identity_repository_test.dart' show repository;
import 'desktop_main_kds_test.dart' show KitchenApi;
import 'desktop_schedule_test.dart' show WorkforceFake;
import 'desktop_test_helpers.dart' show setWindow, windowSizes;

/// The Barista pages beside the tickets: the queue filters, the history of finished tickets and the notifications.
http.Response _json(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// The kitchen fake, plus the finished tickets (`history=true`) and the staff notifications.
class PagesApi {
  final kitchen = KitchenApi();
  final work = WorkforceFake();
  final readNotifications = <String>[];

  /// The signed-in user is `user-id` (called Phúc, as the kitchen fake names the one who accepts).
  Map<String, dynamic> finished(
    String id,
    String code,
    String status, {
    String? by,
    String? byId,
    String? table,
  }) {
    final created = DateTime.now().toUtc().subtract(const Duration(hours: 2));
    return {
      'ticket': {
        'id': id,
        'orderId': 'order-$id',
        'orderCode': code,
        'tableNumber': table,
        'status': status,
        'remakeCount': 0,
        'totalCups': 2,
        'createdAtUtc': created.toIso8601String(),
        'readyAtUtc': status == 'Cancelled'
            ? null
            : created.add(const Duration(minutes: 7)).toIso8601String(),
      },
      'fulfillmentMode': 'WholeOrder',
      'recoveryHoldReason': null,
      'cancellationPending': false,
      'acceptance': by == null
          ? null
          : {
              'acceptedBy': byId,
              'acceptedName': by,
              'acceptedAtUtc': created.toIso8601String(),
              'completedAtUtc': null,
            },
    };
  }

  late final history = [
    finished(
      'h-1',
      'ORD-H1',
      'Completed',
      by: 'Phúc',
      byId: 'user-id',
      table: 'S01',
    ),
    finished('h-2', 'ORD-H2', 'Completed', by: 'Lan', byId: 'other-id'),
    finished('h-3', 'ORD-H3', 'Cancelled', table: 'S02'),
  ];

  late final notifications = [
    {
      'id': 'n1',
      'kind': 'NewOrder',
      'title': 'Đơn mới BAR-009',
      'body': 'Đơn đã thanh toán, cần pha.',
      'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
      'isRead': false,
    },
    {
      'id': 'n2',
      'kind': 'Remake',
      'title': 'Có đơn cần làm lại',
      'body': 'Lý do: nhầm đá',
      'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
      'isRead': false,
    },
    {
      'id': 'n3',
      'kind': 'NewOrder',
      'title': 'Đơn mới BAR-007',
      'body': 'Đơn đã thanh toán, cần pha.',
      'createdAtUtc': DateTime.now().toUtc().toIso8601String(),
      'isRead': true,
    },
  ];

  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    final query = request.url.queryParameters;
    if (request.method == 'GET' && path.endsWith('/barista/tickets')) {
      if (query['history'] == 'true') {
        return _json({'items': history, 'offset': 0, 'hasMore': false});
      }
    }
    final detail = history.where(
      (h) => path.endsWith('/tickets/${h['ticket']['id']}'),
    );
    if (request.method == 'GET' && detail.isNotEmpty) {
      return _json({
        ...detail.first,
        'areaName': 'Tầng trệt',
        'items': [
          {
            'id': 'item-1',
            'productName': 'Latte',
            'quantity': 2,
            'note': 'Ít đá',
          },
        ],
        'cups': <Object>[],
        'printJobs': <Object>[],
      });
    }
    if (path.endsWith('/staff/notifications')) {
      return _json({'items': notifications});
    }
    if (request.method == 'POST' && path.contains('/staff/notifications/')) {
      readNotifications.add(path.split('/').reversed.elementAt(1));
      return _json(<String, dynamic>{});
    }
    return await work.route(request) ?? await kitchen.handle(request);
  }
}

void main() {
  Future<PagesApi> pumpBarista(
    WidgetTester tester, {
    Size size = const Size(1366, 768),
    double textScale = 1.0,
  }) async {
    setWindow(tester, size, textScale: textScale);
    final api = PagesApi();
    final session = DesktopSession(
      MainDesktopAuth(repository(MockClient(api.handle)), tenantCode: 't'),
    );
    addTearDown(session.dispose);
    await session.loadBranches();
    expect(
      await session.signIn(account: 'a', password: 'b', branchId: 'branch-id'),
      isTrue,
    );
    await tester.pumpWidget(DesktopApp(session: session));
    await tester.pump();
    await tester.pump();
    await tester.pump();
    return api;
  }

  Future<void> open(WidgetTester tester, String section) async {
    final item = find.byKey(Key('barista-section-$section'));
    await tester.ensureVisible(item);
    await tester.pump();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  Finder tile(String code) => find.byKey(Key('history-ticket-$code'));

  group('the sidebar', () {
    testWidgets('lists the four parts under Pha chế, in order', (tester) async {
      await pumpBarista(tester);
      final ys = [
        for (final s in ['tickets', 'history', 'notifications', 'schedule'])
          tester.getTopLeft(find.byKey(Key('barista-section-$s'))).dy,
      ];
      expect([...ys]..sort(), ys);
      expect(find.text('Lịch sử phiếu'), findsWidgets);
      expect(find.text('Thông báo'), findsWidgets);
    });

    testWidgets('shows the unread notifications as a number once read', (
      tester,
    ) async {
      await pumpBarista(tester);
      await open(tester, 'notifications');
      final badge = find.descendant(
        of: find.byKey(const Key('barista-section-notifications')),
        matching: find.text('2'),
      );
      expect(badge, findsOneWidget);
    });
  });

  group('the queue filters', () {
    testWidgets('search narrows the tickets by order code', (tester) async {
      await pumpBarista(tester);
      expect(find.byKey(const Key('kds-ticket-BAR-001')), findsOneWidget);
      expect(find.byKey(const Key('kds-ticket-BAR-002')), findsOneWidget);
      await tester.enterText(find.byKey(const Key('kds-search')), 'bar-002');
      await tester.pump();
      expect(find.byKey(const Key('kds-ticket-BAR-001')), findsNothing);
      expect(find.byKey(const Key('kds-ticket-BAR-002')), findsOneWidget);
    });

    testWidgets(
      'the chips count the tickets and "Của tôi" keeps the accepted ones',
      (tester) async {
        final api = await pumpBarista(tester);
        // BAR-002 is being made by this barista; BAR-001 waits for someone.
        expect(find.text('Tất cả (2)'), findsOneWidget);
        expect(find.text('Của tôi (1)'), findsOneWidget);
        expect(find.text('Làm lại (0)'), findsOneWidget);
        expect(find.text('Chờ lâu (0)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('kds-quick-mine')));
        await tester.pump();
        expect(find.byKey(const Key('kds-ticket-BAR-001')), findsNothing);
        expect(find.byKey(const Key('kds-ticket-BAR-002')), findsOneWidget);
        api.kitchen.t1Accepted = true;
        api.kitchen.t1Status = 'Brewing';
        await tester.tap(find.byKey(const Key('kds-refresh')));
        await tester.pumpAndSettle();
        expect(find.text('Của tôi (2)'), findsOneWidget);
        expect(find.byKey(const Key('kds-ticket-BAR-001')), findsOneWidget);
      },
    );

    test(
      '"Chờ lâu" counts a ticket that has waited ten minutes and is not ready',
      () async {
        final api = PagesApi();
        final identity = repository(MockClient(api.handle));
        await identity.login('barista', 'test');
        var now = DateTime.now();
        final c = DesktopKdsController(
          source: MainKdsSource(
            MainOperationsRepository(identity),
            'branch-id',
          ),
          actorName: 'Phúc',
          now: () => now,
        );
        await c.load();
        expect(c.countQuick(KdsQuick.late), 0, reason: 'made four minutes ago');
        now = now.add(const Duration(minutes: 7));
        expect(c.countQuick(KdsQuick.late), 2);
        c.setQuick(KdsQuick.late);
        expect(c.count(KdsColumn.waiting) + c.count(KdsColumn.brewing), 2);
        c.dispose();
      },
    );
  });

  group('the history', () {
    testWidgets('opens on the tickets this barista made, newest first', (
      tester,
    ) async {
      await pumpBarista(tester);
      await open(tester, 'history');
      expect(tile('ORD-H1'), findsOneWidget);
      expect(tile('ORD-H2'), findsNothing);
      expect(tile('ORD-H3'), findsNothing);
      expect(find.text('Của tôi (1)'), findsOneWidget);
      expect(find.text('Cả quầy (3)'), findsOneWidget);
      expect(find.text('Đã hủy (1)'), findsOneWidget);
    });

    testWidgets('"Cả quầy" and "Đã hủy" widen and narrow the list', (
      tester,
    ) async {
      await pumpBarista(tester);
      await open(tester, 'history');
      await tester.tap(find.byKey(const Key('history-scope-all')));
      await tester.pump();
      expect([
        tile('ORD-H1'),
        tile('ORD-H2'),
        tile('ORD-H3'),
      ], everyElement(findsOneWidget));
      await tester.tap(find.byKey(const Key('history-scope-cancelled')));
      await tester.pump();
      expect(tile('ORD-H3'), findsOneWidget);
      expect(tile('ORD-H1'), findsNothing);
    });

    testWidgets('search finds a ticket by code and says so when nothing fits', (
      tester,
    ) async {
      await pumpBarista(tester);
      await open(tester, 'history');
      await tester.tap(find.byKey(const Key('history-scope-all')));
      await tester.pump();
      await tester.enterText(find.byKey(const Key('history-search')), 'h2');
      await tester.pump();
      expect(tile('ORD-H2'), findsOneWidget);
      expect(tile('ORD-H1'), findsNothing);
      await tester.enterText(find.byKey(const Key('history-search')), 'zzz');
      await tester.pump();
      expect(find.text('Không có phiếu nào'), findsOneWidget);
    });

    testWidgets('selecting a ticket reads its lines', (tester) async {
      await pumpBarista(tester);
      await open(tester, 'history');
      await tester.tap(tile('ORD-H1'));
      await tester.pumpAndSettle();
      expect(find.text('Latte'), findsOneWidget);
      expect(find.text('Ghi chú: Ít đá'), findsOneWidget);
    });

    testWidgets(
      'a narrow window shows the detail on its own, with a way back',
      (tester) async {
        await pumpBarista(tester, size: const Size(640, 480));
        await open(tester, 'history');
        await tester.tap(tile('ORD-H1'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('history-back')), findsOneWidget);
        expect(tile('ORD-H1'), findsNothing);
        await tester.tap(find.byKey(const Key('history-back')));
        await tester.pumpAndSettle();
        expect(tile('ORD-H1'), findsOneWidget);
      },
    );
  });

  group('the sidebar has settings last', () {
    testWidgets('the fifth item is Cài đặt', (tester) async {
      await pumpBarista(tester);
      final settings = tester.getTopLeft(
        find.byKey(const Key('barista-section-settings')),
      );
      final schedule = tester.getTopLeft(
        find.byKey(const Key('barista-section-schedule')),
      );
      expect(settings.dy, greaterThan(schedule.dy));
    });
  });

  group('the notifications', () {
    testWidgets('list the Barista kinds, and opening one marks it read', (
      tester,
    ) async {
      final api = await pumpBarista(tester);
      await open(tester, 'notifications');
      expect(find.byKey(const Key('notification-n1')), findsOneWidget);
      expect(find.byKey(const Key('notification-n2')), findsOneWidget);
      expect(find.byKey(const Key('notices-filter-newOrder')), findsOneWidget);
      expect(find.byKey(const Key('notices-filter-remake')), findsOneWidget);
      expect(find.byKey(const Key('notices-filter-bill')), findsNothing);
      await tester.tap(find.byKey(const Key('notification-n1')));
      await tester.pumpAndSettle();
      expect(api.readNotifications, ['n1']);
    });

    testWidgets('a filter keeps one kind', (tester) async {
      await pumpBarista(tester);
      await open(tester, 'notifications');
      await tester.tap(find.byKey(const Key('notices-filter-remake')));
      await tester.pump();
      expect(find.byKey(const Key('notification-n2')), findsOneWidget);
      expect(find.byKey(const Key('notification-n1')), findsNothing);
    });

    testWidgets('a new order leads back to the tickets', (tester) async {
      await pumpBarista(tester);
      await open(tester, 'notifications');
      await tester.tap(find.byKey(const Key('notification-n1')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('notice-open')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('kds-ticket-BAR-001')), findsOneWidget);
    });
  });

  group('the settings', () {
    testWidgets('show the account, the connection, the slips and the version', (
      tester,
    ) async {
      await pumpBarista(tester);
      await open(tester, 'settings');
      expect(find.text('Tài khoản'), findsOneWidget);
      expect(find.text('Kết nối'), findsOneWidget);
      expect(find.text('Phiếu và tem'), findsOneWidget);
      expect(find.text('AICOS Quầy pha chế (Windows)'), findsOneWidget);
      expect(find.byKey(const Key('settings-version')), findsOneWidget);
      expect(
        find.byKey(const Key('settings-barista-print-note')),
        findsOneWidget,
      );
      expect(find.text('Máy in K80'), findsNothing, reason: 'a cashier thing');
      expect(find.text('Thu tiền'), findsNothing);
    });

    testWidgets('sign out asks first and then leaves the workspace', (
      tester,
    ) async {
      await pumpBarista(tester);
      await open(tester, 'settings');
      await tester.tap(find.byKey(const Key('settings-sign-out')));
      await tester.pumpAndSettle();
      expect(find.text('Đăng xuất?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Đăng xuất'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('barista-section-settings')), findsNothing);
    });
  });

  group('the new pages fit every window, with normal and big text', () {
    for (final entry in windowSizes.entries) {
      for (final scale in [1.0, 1.6]) {
        testWidgets('at ${entry.key} with text x$scale', (tester) async {
          await pumpBarista(tester, size: entry.value, textScale: scale);
          expect(tester.takeException(), isNull, reason: 'the tickets');
          for (final section in ['history', 'notifications', 'settings']) {
            await open(tester, section);
            expect(tester.takeException(), isNull, reason: 'the $section page');
          }
        });
      }
    }
  });
}
