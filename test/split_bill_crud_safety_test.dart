import 'dart:async';
import 'dart:convert';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_split_bill_repository.dart';
import 'package:aicos_mobile/screens/main_split_bill_screen.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/billing/split_plan_leave_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'table_transfer_split_test.dart' show identity, reply, splitPlan;

class _Api {
  JsonObject plan = splitPlan();
  final writes = <http.Request>[];
  bool loseAck = false,
      failRead = false,
      rejectSave = false,
      lockAfterAck = false,
      failReadAfterAck = false;

  Future<http.Response> handle(http.Request r) async {
    expect(r.url.path, '/api/v1/payments/bills/bill-id/split-plan');
    if (r.method == 'GET') {
      return reply(failRead ? {} : plan, failRead ? 503 : 200);
    }
    expect(r.method, 'PUT');
    writes.add(r);
    if (rejectSave) return reply({}, 409);
    final body = jsonDecode(r.body) as JsonObject;
    plan = splitPlan(
      version: (plan['version'] as int) + 1,
      groups: jsonObjects(body['groups']),
    );
    if (loseAck) {
      loseAck = false;
      throw TimeoutException('Lost ACK after save');
    }
    final receipt = plan;
    if (lockAfterAck) plan = {...plan, 'rootStatus': 'PAID', 'editable': false};
    if (failReadAfterAck) failRead = true;
    return reply(receipt);
  }

  Future<MainSplitBillRepository> repository() async => MainSplitBillRepository(
    await identity(handle),
    'bill-id',
    'session-1',
    'branch-id',
  );
}

Future<void> _open(WidgetTester tester, _Api api) async {
  final repo = await api.repository();
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Builder(
          builder: (context) => FilledButton(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => MainSplitBillScreen(repository: repo),
              ),
            ),
            child: const Text('Mở phân bổ'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở phân bổ'));
  await tester.pumpAndSettle();
}

Future<void> _add(WidgetTester tester) async {
  await tester.tap(find.text('Thêm nhóm'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField), 'Nhóm A');
  await tester.tap(find.text('Xác nhận'));
  await tester.pumpAndSettle();
}

void main() {
  test(
    'an old PUT receipt cannot reopen edits after the current Bill is locked',
    () async {
      final api = _Api()..lockAfterAck = true;
      final repo = await api.repository();
      await repo.refresh();
      await repo.save([]);
      expect(repo.plan!['rootStatus'], 'PAID');
      expect(repo.plan!['editable'], isFalse);
      expect(() => repo.save([]), throwsException);
      expect(api.writes, hasLength(1));
    },
  );

  test(
    'confirmed PUT plus failed read requires GET recovery, never a second PUT',
    () async {
      final api = _Api()..failReadAfterAck = true;
      final repo = await api.repository();
      await repo.refresh();
      await expectLater(repo.save([]), throwsException);
      expect(repo.plan, isNull);
      expect(repo.uncertain, isFalse);
      api.failRead = false;
      await repo.refresh();
      expect(repo.plan!['version'], 1);
      expect(api.writes, hasLength(1));
    },
  );

  test(
    'failed refresh invalidates the editable snapshot before another save',
    () async {
      final api = _Api();
      final repo = await api.repository();
      await repo.refresh();
      api.failRead = true;
      await expectLater(repo.refresh(), throwsException);
      expect(repo.plan, isNull);
      expect(() => repo.save([]), throwsException);
      expect(api.writes, isEmpty);
    },
  );

  testWidgets(
    'create, rename and delete empty groups persist through the existing PUT API',
    (tester) async {
      final api = _Api();
      await _open(tester, api);
      await _add(tester);
      expect(find.textContaining('Có thay đổi chưa lưu'), findsOneWidget);
      await tester.tap(find.text('Đổi tên'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField), 'Nhóm B');
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu phân bổ'));
      await tester.pumpAndSettle();
      expect(jsonObjects(api.plan['groups']).single['name'], 'Nhóm B');
      expect(find.textContaining('Có thay đổi chưa lưu'), findsNothing);
      await tester.tap(find.text('Xóa nhóm'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lưu phân bổ'));
      await tester.pumpAndSettle();
      expect(jsonObjects(api.plan['groups']), isEmpty);
      expect(api.plan['rootTotal'], 150000);
      expect(api.writes, hasLength(2));
      expect(
        api.writes.map((r) => r.headers['Idempotency-Key']).toSet(),
        hasLength(2),
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'back asks before discarding local groups and never writes when discarded',
    (tester) async {
      final api = _Api();
      await _open(tester, api);
      await _add(tester);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
      await tester.tap(find.text('Ở lại'));
      await tester.pumpAndSettle();
      expect(find.text('Nhóm A'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ thay đổi và thoát'));
      await tester.pumpAndSettle();
      expect(find.byType(MainSplitBillScreen), findsNothing);
      expect(api.writes, isEmpty);
    },
  );

  testWidgets(
    'lost save ACK warns on exit and a fresh GET recovers actual groups',
    (tester) async {
      final api = _Api()..loseAck = true;
      await _open(tester, api);
      await _add(tester);
      await tester.tap(find.text('Lưu phân bổ'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Gửi lại yêu cầu cũ'),
        150,
        scrollable: find
            .descendant(
              of: find.byType(MainSplitBillScreen),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(find.text('Gửi lại yêu cầu cũ'), findsOneWidget);
      expect(
        tester
            .widget<OutlinedButton>(
              find.widgetWithText(OutlinedButton, 'Thêm nhóm'),
            )
            .onPressed,
        isNull,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(SplitPlanLeaveDialog), findsOneWidget);
      expect(find.text('Kết quả lưu chưa xác minh'), findsOneWidget);
      await tester.tap(find.text('Đóng và kiểm tra sau'));
      await tester.pumpAndSettle();
      await _open(tester, api);
      expect(find.text('Nhóm A'), findsOneWidget);
      expect(find.textContaining('Có thay đổi chưa lưu'), findsNothing);
      expect(api.writes, hasLength(1));
      expect(api.plan['rootTotal'], 150000);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'stale save can reload after explicit discard and retain draft when refused',
    (tester) async {
      final api = _Api()..rejectSave = true;
      await _open(tester, api);
      await _add(tester);
      await tester.tap(find.text('Lưu phân bổ'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Tải lại phân bổ'));
      await tester.pumpAndSettle();
      expect(find.text('Bỏ thay đổi để tải lại?'), findsOneWidget);
      await tester.tap(find.text('Ở lại'));
      await tester.pumpAndSettle();
      expect(find.text('Nhóm A'), findsOneWidget);
      api.plan = splitPlan(
        version: 1,
        groups: [
          {
            'id': 'existing',
            'name': 'Nhóm từ hệ thống',
            'items': <JsonObject>[],
          },
        ],
      );
      await tester.tap(find.byTooltip('Tải lại phân bổ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ thay đổi và tải lại'));
      await tester.pumpAndSettle();
      expect(find.text('Nhóm từ hệ thống'), findsOneWidget);
      expect(find.text('Nhóm A'), findsNothing);
      expect(find.textContaining('Có thay đổi chưa lưu'), findsNothing);
      expect(api.writes, hasLength(1));
      expect(tester.takeException(), isNull);
    },
  );
}
