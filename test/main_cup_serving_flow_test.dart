import 'dart:convert';

import 'package:aicos_mobile/models/main_cup_serving.dart';
import 'package:aicos_mobile/repositories/main_cup_serving_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/widgets/serving/main_cup_serving_panel.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'main_identity_repository_test.dart' show authResponse;

Map<String, dynamic> cupRow(int index, String state, {String? owner}) => {
  'productName': 'Bạc xỉu $index',
  'cup': {
    'id': 'cup-$index',
    'orderCupIndex': index,
    'version': 2,
    'preparationCycle': 1,
    'preparation': 'Ready',
    'service': state,
  },
  'claim': owner == null
      ? null
      : {
          'id': 'claim-$index',
          'ownerUserId': owner,
          'fence': 1,
          'leaseExpiresAtUtc': '2026-11-07T12:02:00Z',
        },
};

http.Response cupsResponse(List<Map<String, dynamic>> cups) => http.Response(
  jsonEncode({
    'serverTimeUtc': '2026-11-07T12:00:00Z',
    'leasePolicyApproved': true,
    'eligibleForBar': true,
    'cups': cups,
  }),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<void> mountPanel(
  WidgetTester tester,
  Future<http.Response> Function(http.Request) handler,
) async {
  final identity = MainIdentityRepository(
    MainBackendClient(
      baseUrl: Uri.parse('https://test.invalid'),
      client: MockClient((request) async {
        if (request.url.path.endsWith('/login')) return authResponse();
        if (request.url.path.endsWith('/staff/display-names')) {
          return http.Response('[]', 200);
        }
        return handler(request);
      }),
    ),
  );
  await identity.login('cashier', 'secret');
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          child: MainCupServingPanel(
            orderId: 'order-1',
            repository: MainCupServingRepository(identity),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> tapText(WidgetTester tester, String text) async {
  final target = find.text(text);
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets('filters retain whole-order progress at $width', (
      tester,
    ) async {
      tester.view.physicalSize = Size(width, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await mountPanel(
        tester,
        (_) async => cupsResponse([
          cupRow(1, 'Available'),
          cupRow(2, 'Reserved', owner: 'user-id'),
          cupRow(3, 'Carrying', owner: 'other'),
          cupRow(4, 'Served'),
        ]),
      );
      await tapText(tester, 'Ly của tôi (1)');
      expect(find.text('Bạc xỉu 2'), findsOneWidget);
      expect(find.text('Bạc xỉu 1'), findsNothing);
      expect(find.text('Bạc xỉu 3'), findsNothing);
      expect(find.text('Đã giao 1/4 ly'), findsOneWidget);
      await tapText(tester, 'Đã giao (1)');
      expect(find.text('Bạc xỉu 4'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('claim pickup serve require confirmation and fresh version', (
    tester,
  ) async {
    var state = 'Available';
    var version = 2;
    final posts = <http.Request>[];
    await mountPanel(tester, (request) async {
      if (request.method == 'GET') {
        final cup = cupRow(
          1,
          state,
          owner: {'Reserved', 'Carrying'}.contains(state) ? 'user-id' : null,
        );
        (cup['cup'] as Map)['version'] = version;
        return cupsResponse([cup]);
      }
      final body = jsonDecode(request.body) as Map;
      expect(body['expectedVersion'], version);
      expect(body['expectedCycle'], 1);
      if (state != 'Available') {
        expect(body['claimId'], 'claim-1');
        expect(body['fence'], 1);
      }
      posts.add(request);
      state = switch (request.url.path.split('/').last) {
        'claim' => 'Reserved',
        'pickup' => 'Carrying',
        'serve' => 'Served',
        _ => throw StateError('Unexpected action'),
      };
      version++;
      return http.Response('{}', 200);
    });
    await tapText(tester, 'Nhận ly');
    expect(posts.length, 1);
    await tapText(tester, 'Đã lấy tại Bar');
    expect(posts.length, 1);
    await tapText(tester, 'Quay lại');
    expect(posts.length, 1);
    await tapText(tester, 'Đã lấy tại Bar');
    await tapText(tester, 'Xác nhận');
    expect(posts.length, 2);
    await tapText(tester, 'Đã giao khách');
    expect(posts.length, 2);
    await tapText(tester, 'Xác nhận');
    expect(posts.length, 3);
    expect(
      posts.map((request) => request.headers['Idempotency-Key']).toSet().length,
      3,
    );
    expect(find.text('Đã giao 1/1 ly'), findsOneWidget);
    expect(find.text('Nhận ly'), findsNothing);
    expect(find.text('Đã giao khách'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('409 refresh preserves rejection and shows actual owner', (
    tester,
  ) async {
    var claimed = false;
    var posts = 0;
    await mountPanel(tester, (request) async {
      if (request.method == 'GET') {
        return cupsResponse([
          cupRow(
            1,
            claimed ? 'Reserved' : 'Available',
            owner: claimed ? 'other' : null,
          ),
        ]);
      }
      posts++;
      claimed = true;
      return http.Response('{"errorCode":"serving.stale"}', 409);
    });
    await tapText(tester, 'Nhận ly');
    expect(find.textContaining('Ly đã thay đổi'), findsOneWidget);
    expect(find.text('Người nhận: other'), findsOneWidget);
    expect(find.text('Thử lại yêu cầu cũ'), findsNothing);
    expect(find.text('Nhận ly'), findsNothing);
    expect(posts, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('failed refresh blocks stale actions until successful refresh', (
    tester,
  ) async {
    var offline = false;
    var posts = 0;
    await mountPanel(tester, (request) async {
      if (request.method == 'POST') posts++;
      if (offline) throw http.ClientException('offline');
      return cupsResponse([cupRow(1, 'Available')]);
    });
    offline = true;
    await tapText(tester, 'Cập nhật trạng thái');
    expect(
      find.textContaining('Đang hiển thị dữ liệu lần tải trước'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Nhận ly'),
          )
          .onPressed,
      isNull,
    );
    offline = false;
    await tapText(tester, 'Cập nhật trạng thái');
    expect(
      tester
          .widget<OutlinedButton>(
            find.widgetWithText(OutlinedButton, 'Nhận ly'),
          )
          .onPressed,
      isNotNull,
    );
    expect(posts, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('resuming app reads state without replaying mutations', (
    tester,
  ) async {
    var reads = 0;
    await mountPanel(tester, (request) async {
      expectSync(request.method, 'GET');
      reads++;
      return cupsResponse([]);
    });
    expect(find.textContaining('Chưa có dữ liệu từng ly'), findsOneWidget);
    final before = reads;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pumpAndSettle();
    expect(reads, before + 1);
    await tester.pumpWidget(const SizedBox());
  });

  test('served cup is not overdue because of a historical claim', () {
    final row = cupRow(1, 'Served', owner: 'user-id');
    final cup = MainCup.fromJson(row);
    expect(cup.overdue(DateTime.utc(2026, 11, 8)), isFalse);
  });
}
