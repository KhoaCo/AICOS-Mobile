import 'dart:convert';

import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/models/payslip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../main_identity_repository_test.dart' show repository;
import 'cashier_api_fake.dart';
import 'desktop_main_kds_test.dart' show KitchenApi;
import 'desktop_shifts_notifications_test.dart' show openTab;
import 'desktop_test_helpers.dart' show setWindow;

/// The workforce service as far as the payslips go: the employee's payslips, the confirmation that money arrived, the salary account.
class PayFake {
  final requests = <({String method, String path, Object? body})>[];
  int status = 200;
  final slips = <Map<String, dynamic>>[
    {
      'periodId': 'p-nov',
      'branchId': 'branch-id',
      'kind': 'Staff',
      'from': '2026-11-01',
      'to': '2026-11-30',
      'periodStatus': 'Paid',
      'workedDays': 24,
      'regularHours': 190.5,
      'replacementHours': 8,
      'basePay': 6000000,
      'replacementPay': 240000,
      'adjustments': 300000,
      'grossPay': 6540000,
      'netPay': 6040000,
      'bankName': 'VCB',
      'bankAccountHint': '••••6789',
      'isPaid': true,
      'paidAtUtc': '2026-12-05T03:00:00Z',
      'payoutMethod': 'BankTransfer',
      'payoutReference': 'FT123',
      'paidDays': 25,
      'paidLeaveDays': 1,
      'allowance': 200000,
      'bonus': 100000,
      'attendanceBonus': 0,
      'advance': 500000,
      'paidByName': 'Quản lý Hòa',
      'contractType': 'FullTime',
      'receivedAtUtc': null,
      'branchName': 'Quận 1',
    },
    {
      'periodId': 'p-oct',
      'branchId': 'branch-id',
      'kind': 'Staff',
      'from': '2026-10-01',
      'to': '2026-10-31',
      'periodStatus': 'Finalized',
      'workedDays': 20,
      'regularHours': 160,
      'replacementHours': 0,
      'basePay': 5000000,
      'replacementPay': 0,
      'adjustments': -400000,
      'grossPay': 5000000,
      'netPay': 4600000,
      'bankName': null,
      'bankAccountHint': null,
      'isPaid': false,
      'paidAtUtc': null,
      'payoutMethod': null,
      'payoutReference': null,
    },
  ];
  Map<String, dynamic> me = {
    'id': 'e1',
    'contractType': 'FullTime',
    'bankName': null,
    'bankAccountNumber': null,
    'bankAccountName': null,
  };

  http.Response _ok(Object body) => http.Response(
    jsonEncode(body),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'},
  );

  Future<http.Response?> route(http.Request request) async {
    final path = request.url.path;
    if (!path.startsWith('/api/v1/workforce/')) return null;
    requests.add((
      method: request.method,
      path: path,
      body: request.body.isEmpty ? null : jsonDecode(request.body),
    ));
    if (status != 200) return http.Response('{}', status);
    if (path.endsWith('/payroll/payslips/mine')) return _ok(slips);
    if (path.endsWith('/received') && request.method == 'POST') {
      final id = path.split('/')[path.split('/').length - 2];
      final slip = slips.firstWhere((s) => s['periodId'] == id);
      slip['receivedAtUtc'] = '2026-12-06T02:00:00Z';
      return http.Response('', 204);
    }
    if (path.endsWith('/employees/me/bank-account')) {
      final body = jsonDecode(request.body) as Map<String, dynamic>;
      me = {
        ...me,
        'bankName': body['bankName'],
        'bankAccountNumber': body['accountNumber'],
        'bankAccountName': body['accountName'],
      };
      return _ok(me);
    }
    if (path.endsWith('/employees/me')) return _ok(me);
    // The other workforce reads of the app (the schedule) are empty here.
    return _ok(const <Object>[]);
  }
}

Future<PayFake> openPayslips(WidgetTester tester, {PayFake? pay}) async {
  final fake = pay ?? PayFake();
  final api = CashierApi()..extraRoutes = fake.route;
  await pumpCashier(tester, api: api);
  await openTab(tester, 'payslips');
  return fake;
}

String text(WidgetTester tester, String key) =>
    tester.widget<Text>(find.byKey(Key(key))).data!;

void main() {
  testWidgets(
    'Bảng lương lists the periods and shows the newest as a payslip, as the website does',
    (tester) async {
      final pay = await openPayslips(tester);
      expect(find.text('Bảng lương'), findsWidgets);
      expect(find.byKey(const Key('payslip-row-p-nov')), findsOneWidget);
      expect(find.byKey(const Key('payslip-row-p-oct')), findsOneWidget);
      expect(find.byKey(const Key('payslip-detail-p-nov')), findsOneWidget);
      expect(text(tester, 'payslip-net'), '6.040.000đ');
      // Income: base, replacement, allowance, bonus; the advance is the deduction.
      for (final label in [
        'Lương theo công',
        'Ca thay thế',
        'Phụ cấp',
        'Thưởng',
        'Tạm ứng',
      ]) {
        expect(find.text(label), findsWidgets, reason: label);
      }
      expect(find.text('Thưởng chuyên cần'), findsNothing);
      expect(find.text('25 ngày công'), findsOneWidget);
      expect(find.text('Quản lý Hòa'), findsOneWidget);
      expect(find.text('Gồm 1 ngày phép có lương'), findsOneWidget);
      expect(find.text('Chờ bạn xác nhận'), findsWidgets);
      // Both periods carry money nobody confirmed yet: 6.040.000 + 4.600.000.
      expect(
        find.descendant(
          of: find.byKey(const Key('payslip-not-received')),
          matching: find.text('10.640.000đ'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const Key('payslip-account')),
          matching: find.textContaining('Chưa có'),
        ),
        findsOneWidget,
      );
      expect(pay.requests.where((r) => r.method != 'GET'), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the menu counts the payslips waiting for the employee', (
    tester,
  ) async {
    await openPayslips(tester);
    expect(
      find.descendant(
        of: find.byKey(const Key('cashier-tab-payslips')),
        matching: find.text('1'),
      ),
      findsOneWidget,
    );
  });

  testWidgets(
    'confirming the money arrived is sent to the Backend and the payslip says so',
    (tester) async {
      final pay = await openPayslips(tester);
      await tester.ensureVisible(find.byKey(const Key('payslip-confirm')));
      await tester.tap(find.byKey(const Key('payslip-confirm')));
      await tester.pumpAndSettle();
      final posts = pay.requests.where((r) => r.method == 'POST').toList();
      expect(posts, hasLength(1));
      expect(
        posts.single.path,
        '/api/v1/workforce/payroll/payslips/p-nov/received',
      );
      expect(find.byKey(const Key('payslip-confirm')), findsNothing);
      expect(find.text('Đã nhận'), findsWidgets);
      expect(
        find.text('Đã xác nhận bạn nhận được tiền lương.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'an older period without a breakdown shows its adjustment as an advance and offers no confirmation',
    (tester) async {
      await openPayslips(tester);
      await tester.tap(find.byKey(const Key('payslip-row-p-oct')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('payslip-detail-p-oct')), findsOneWidget);
      expect(text(tester, 'payslip-net'), '4.600.000đ');
      expect(find.text('−400.000đ'), findsOneWidget);
      expect(find.text('Chưa chuyển'), findsWidgets);
      expect(find.byKey(const Key('payslip-confirm')), findsNothing);
    },
  );

  testWidgets(
    'the salary account is checked as the Backend will, then saved with the name in capitals',
    (tester) async {
      final pay = await openPayslips(tester);
      await tester.tap(find.byKey(const Key('payslip-account-edit')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('pay-bank')), 'VCB');
      await tester.enterText(find.byKey(const Key('pay-number')), '12 34');
      await tester.enterText(find.byKey(const Key('pay-name')), 'nguyen van a');
      await tester.tap(find.byKey(const Key('pay-save')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('pay-account-problem')), findsOneWidget);
      expect(pay.requests.where((r) => r.method == 'PUT'), isEmpty);

      await tester.enterText(find.byKey(const Key('pay-number')), '0011223344');
      await tester.tap(find.byKey(const Key('pay-save')));
      await tester.pumpAndSettle();
      final put = pay.requests.where((r) => r.method == 'PUT').single;
      expect(put.path, '/api/v1/workforce/employees/me/bank-account');
      expect(put.body, {
        'bankName': 'VCB',
        'accountNumber': '0011223344',
        'accountName': 'NGUYEN VAN A',
      });
      expect(find.byKey(const Key('pay-save')), findsNothing);
      expect(find.text('VCB · ••••3344'), findsOneWidget);
    },
  );

  testWidgets('an account with no employee profile is told so', (tester) async {
    await openPayslips(tester, pay: PayFake()..status = 404);
    expect(find.textContaining('chưa có hồ sơ nhân viên'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
  });

  testWidgets('no finalized period yet says what will appear', (tester) async {
    await openPayslips(tester, pay: PayFake()..slips.clear());
    expect(find.byKey(const Key('payslip-empty')), findsOneWidget);
    expect(find.text('Chưa có kỳ lương nào được chốt.'), findsOneWidget);
  });

  testWidgets('the Barista has the same Bảng lương', (tester) async {
    setWindow(tester, const Size(1366, 768));
    final kitchen = KitchenApi();
    final pay = PayFake();
    final session = DesktopSession(
      MainDesktopAuth(
        repository(
          MockClient(
            (request) async =>
                await pay.route(request) ?? await kitchen.handle(request),
          ),
        ),
        tenantCode: 't',
      ),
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
    expect(pay.requests, isEmpty, reason: 'nothing is read until it is opened');
    final item = find.byKey(const Key('barista-section-payslips'));
    await tester.ensureVisible(item);
    await tester.tap(item);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('payslip-detail-p-nov')), findsOneWidget);
  });

  test('a payslip is split into the lines of the website', () {
    final slip = Payslip.fromJson({
      'periodId': 'p',
      'from': '2026-11-01',
      'to': '2026-11-30',
      'basePay': 1000,
      'replacementPay': 0,
      'adjustments': 0,
      'grossPay': 1000,
      'netPay': 1000,
      'isPaid': false,
    });
    expect([for (final p in slip.parts) p.key], ['base']);
    expect(slip.statusText, 'Chưa chuyển');
    expect(
      payAccountProblem(const PayAccount(bankName: 'VCB')),
      contains('Nhập đủ'),
    );
    expect(
      payAccountProblem(
        const PayAccount(
          bankName: 'VCB',
          accountNumber: '123456',
          accountName: 'A',
        ),
      ),
      isNull,
    );
    expect(payAccountProblem(const PayAccount()), isNull);
    expect(payHours(7.5), '7,5');
    expect(payHours(8), '8');
  });
}
