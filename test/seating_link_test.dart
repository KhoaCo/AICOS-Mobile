import 'dart:convert';

import 'package:aicos_mobile/models/seating_link.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/screens/main_table_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'fixtures/main_operations_fixtures.dart' show jsonResponse;
import 'main_table_menu_test.dart' show TableMenuApi, menu;

Map<String, dynamic> member(String session, String code) => {
  'sessionId': session,
  'tableId': 'table-$code',
  'tableCode': code,
};

Map<String, dynamic> view(String session, [List<Map<String, dynamic>>? m]) => {
  'sessionId': session,
  'groupId': m == null ? null : 'group-1',
  'members': m ?? [],
};

/// Backend double for seating links. The session list has two open tables.
class SeatingApi extends TableMenuApi {
  Map<String, dynamic> link = view('session-1');
  int linkStatus = 200;
  final changes = <({String method, String body})>[];

  @override
  Future<http.Response> handle(http.Request request) async {
    final path = request.url.path;
    if (path.endsWith('/seating-link')) {
      requests.add(request);
      if (request.method != 'GET') {
        changes.add((method: request.method, body: request.body));
        if (linkStatus != 200) {
          return jsonResponse({'errorCode': 'seating.group_full'}, linkStatus);
        }
        if (request.method == 'POST') {
          link = view('session-1', [
            member('session-1', 'S01'),
            member('session-2', 'S02'),
          ]);
        } else {
          link = view('session-1');
        }
      }
      return jsonResponse(link);
    }
    if (path.endsWith('/qr/sessions')) {
      requests.add(request);
      return jsonResponse([
        for (final s in [('session-1', 'S01'), ('session-2', 'S02')])
          {
            'id': s.$1,
            'tableId': s.$1 == 'session-1' ? 'table-1' : 'table-2',
            'tableCode': s.$2,
            'openedAtUtc': '2026-11-13T07:00:00Z',
            'due': 35000,
          },
      ]);
    }
    return super.handle(request);
  }
}

Future<void> open(WidgetTester tester, SeatingApi api) async {
  final details = await api.details();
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
}

Future<void> openSheet(WidgetTester tester) async {
  await menu(tester);
  await tester.tap(find.text('Ghép bàn · Giữ hóa đơn riêng'));
  await tester.pumpAndSettle();
}

void main() {
  group('SeatingLink model', () {
    test('an unlinked table has no group and no members', () {
      final link = SeatingLink.fromJson(view('s1'));
      expect(link.linked, isFalse);
      expect(link.others, isEmpty);
    });

    test('a group lists the other tables', () {
      final link = SeatingLink.fromJson(
        view('s1', [member('s1', 'S01'), member('s2', 'S02')]),
      );
      expect(link.linked, isTrue);
      expect(link.others.map((m) => m.tableCode), ['S02']);
    });

    test('inconsistent answers are rejected, never trusted', () {
      expect(
        () => SeatingLink.fromJson({
          'sessionId': 's1',
          'groupId': 'g',
          'members': [],
        }),
        throwsFormatException,
      );
      expect(
        () => SeatingLink.fromJson(
          view('s1', [member('s2', 'S02'), member('s3', 'S03')]),
        ),
        throwsFormatException,
      );
      expect(
        () => SeatingLink.fromJson({
          'sessionId': 's1',
          'groupId': null,
          'members': [member('s1', 'S01')],
        }),
        throwsFormatException,
      );
    });
  });

  testWidgets('linking two tables sends one command and keeps bills separate', (
    tester,
  ) async {
    final api = SeatingApi();
    await open(tester, api);
    await openSheet(tester);
    expect(find.textContaining('mỗi bàn vẫn có hóa đơn riêng'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('seating-target-session-1')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('seating-target-session-2')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hai bàn ngồi cùng nhau'), findsOneWidget);
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(api.changes, hasLength(1));
    expect(api.changes.single.method, 'POST');
    expect(jsonDecode(api.changes.single.body), {
      'targetSessionId': 'session-2',
    });
    expect(find.textContaining('S01 + S02'), findsOneWidget);
    expect(api.commands, isEmpty);
    expect(api.writes, isEmpty); // no order, bill or payment command
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a linked table can leave its group', (tester) async {
    final api = SeatingApi()
      ..link = view('session-1', [
        member('session-1', 'S01'),
        member('session-2', 'S02'),
      ]);
    await open(tester, api);
    await openSheet(tester);
    expect(find.text('Đang liên kết với: S02'), findsOneWidget);
    expect(
      find.byKey(const ValueKey('seating-target-session-2')),
      findsNothing,
    );
    await tester.tap(find.byKey(const ValueKey('seating-unlink')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xác nhận'));
    await tester.pumpAndSettle();
    expect(api.changes.single.method, 'DELETE');
    expect(find.textContaining('Đã gỡ liên kết bàn'), findsOneWidget);
    expect(api.writes, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('cancelling the confirmation sends nothing', (tester) async {
    final api = SeatingApi();
    await open(tester, api);
    await openSheet(tester);
    await tester.tap(find.byKey(const ValueKey('seating-target-session-2')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quay lại'));
    await tester.pumpAndSettle();
    expect(api.changes, isEmpty);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'a refused link tells the cashier to reload and changes nothing',
    (tester) async {
      final api = SeatingApi()..linkStatus = 409;
      await open(tester, api);
      await openSheet(tester);
      await tester.tap(find.byKey(const ValueKey('seating-target-session-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      expect(api.changes, hasLength(1));
      expect(find.textContaining('Tải lại trước khi thử tiếp'), findsOneWidget);
      expect(api.writes, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  test('repository refuses a seating answer for another session', () async {
    final api = SeatingApi()..link = view('other-session');
    final details = await api.details();
    addTearDown(details.dispose);
    expect(
      () => details.source.seatingLink('session-1'),
      throwsA(isA<FormatException>()),
    );
  });

  test('repository maps a disabled feature to null, not an error', () async {
    final api = TableMenuApi();
    final details = await api.details();
    addTearDown(details.dispose);
    expect(await details.source.seatingLink('session-1'), isNull);
    expect(
      () => details.source.linkSeating('session-1', 'session-2'),
      throwsA(isA<MainBackendException>()),
    );
  });
}
