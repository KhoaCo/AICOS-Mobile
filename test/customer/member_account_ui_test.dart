import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// R5 screens against the fake Backend: the Account tab as a guest signs in, shows the member, edits the profile, lists vouchers and signs out.

CustomerHub _hub(FakeTableBackend backend) {
  var n = 0;
  final hub = CustomerHub(
    repository: backend.repository(),
    newKey: () => 'op-ui-${++n}',
  );
  addTearDown(() => hub.repository.watchSession(null));
  return hub;
}

/// Taps a control after scrolling it into view (small screens and big text push it below the fold).
Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

Future<void> _signInThroughTheSheet(WidgetTester tester) async {
  await _tap(tester, 'profile-login');
  await tester.enterText(
    find.byKey(const ValueKey('login-email')),
    'khach@aicos.test',
  );
  await tester.enterText(
    find.byKey(const ValueKey('login-password')),
    'Matkhau-123',
  );
  await _tap(tester, 'login-submit');
}

Map<String, dynamic> _voucher(String code, num value) => {
  'id': 'v-$code',
  'code': code,
  'type': 'Redeemed',
  'discountType': 'FixedAmount',
  'value': value,
  'minOrderAmount': null,
  'expiresAtUtc': DateTime.now()
      .toUtc()
      .add(const Duration(days: 20))
      .toIso8601String(),
  'status': 'Active',
  'isExpired': false,
  'branchId': null,
};

/// The big number of one cell of the stats card under the account header.
String _statValue(WidgetTester tester, String key) => tester
    .widget<Text>(
      find
          .descendant(
            of: find.byKey(ValueKey(key)),
            matching: find.byType(Text),
          )
          .first,
    )
    .data!;

void main() {
  testWidgets(
    'a guest signs in, sees the member, and the real Backend hides Demo helpers',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.profile);

      expect(find.byKey(const ValueKey('profile-login')), findsOneWidget);
      expect(find.text('DEMO'), findsNothing);
      await _tap(tester, 'profile-login');
      expect(
        find.byKey(const ValueKey('login-fill-demo')),
        findsNothing,
        reason: 'no Demo account on the real Backend',
      );
      await _tap(tester, 'login-submit');
      expect(
        find.byKey(const ValueKey('login-error')),
        findsNothing,
        reason: 'empty fields are caught by the form',
      );
      expect(backend.requestsTo('/auth/login'), isEmpty);

      await tester.enterText(
        find.byKey(const ValueKey('login-email')),
        'khach@aicos.test',
      );
      await tester.enterText(
        find.byKey(const ValueKey('login-password')),
        'sai-roi',
      );
      await _tap(tester, 'login-submit');
      expect(find.text('Email hoặc mật khẩu chưa đúng.'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('login-password')),
        'Matkhau-123',
      );
      await _tap(tester, 'login-submit');
      expect(
        find.byKey(const ValueKey('profile-display-name')),
        findsOneWidget,
      );
      expect(find.text('Nguyễn Thu Hà'), findsOneWidget);
      expect(
        tester.widget<Text>(find.byKey(const ValueKey('profile-tier'))).data,
        'Thành viên Bạc',
      );
      // The three numbers under the header: vouchers, recent orders, points.
      expect(_statValue(tester, 'profile-stat-points'), '120');
      expect(_statValue(tester, 'profile-stat-vouchers'), '0');
      expect(_statValue(tester, 'profile-stat-orders'), '0');
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'without the customer service the tier and points say "chưa cập nhật", never 0 điểm',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend()..customerServiceDown = true;
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.profile);
      await _signInThroughTheSheet(tester);
      expect(find.text('Nguyễn Thu Hà'), findsOneWidget);
      expect(find.text('Chưa cập nhật hạng và điểm'), findsOneWidget);
      expect(find.textContaining('0 điểm'), findsNothing);
      expect(_statValue(tester, 'profile-stat-points'), '–');

      // The loyalty profile of a new member appears a moment after sign-in: the screen reads it again by itself.
      backend.customerServiceDown = false;
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Thành viên Bạc'), findsOneWidget);
      expect(_statValue(tester, 'profile-stat-points'), '120');
      expect(find.text('Chưa cập nhật hạng và điểm'), findsNothing);
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'editing the profile saves it, and a refused save shows the reason in the sheet',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.profile);
      await _signInThroughTheSheet(tester);

      await _tap(tester, 'profile-edit');
      await tester.enterText(
        find.byKey(const ValueKey('profile-name')),
        'Trần Văn B',
      );
      backend.failNext('/customers/me', status: 500, code: 'boom');
      await _tap(tester, 'profile-save');
      expect(find.byKey(const ValueKey('profile-error')), findsOneWidget);
      expect(find.textContaining('SECRET-SERVER-DETAIL'), findsNothing);
      expect(hub.context.identity!.displayName, 'Nguyễn Thu Hà');

      await _tap(tester, 'profile-save');
      expect(find.byKey(const ValueKey('profile-error')), findsNothing);
      expect(find.text('Trần Văn B'), findsOneWidget);
      expect(backend.profileWrites.last['fullName'], 'Trần Văn B');
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'choosing a birthday opens the date picker without an error and keeps the date',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.profile);
      await _signInThroughTheSheet(tester);

      await _tap(tester, 'profile-edit');
      await _tap(tester, 'profile-birthday');
      // The picker used to throw "No MaterialLocalizations found" (a red screen) because it asked for a language the app has no strings for.
      expect(find.byType(DatePickerDialog), findsOneWidget);
      expect(find.text('Chọn ngày sinh'), findsWidgets);
      await tester.tap(find.text('Chọn').last);
      await tester.pumpAndSettle();
      expect(find.byType(DatePickerDialog), findsNothing);
      expect(find.textContaining('Ngày sinh: '), findsOneWidget);
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'the history screen shows an order placed after sign-in and reloads when opened',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.profile);
      await _signInThroughTheSheet(tester);
      expect(find.text('0 đơn gần đây'), findsOneWidget);

      // An order reaches the member's account while the Account tab is open (another phone, or the shell): opening the screen reads it.
      backend.myOrders.add({
        'id': 'o-x',
        'orderCode': 'ORD-MOI',
        'branchId': 'khong-ro',
        'status': 'Pending',
        'finalAmount': 35000,
        'itemCount': 1,
        'createdAtUtc': '2026-11-28T03:00:00Z',
        'items': [
          {'productName': 'Latte', 'quantity': 1},
        ],
      });
      await _tap(tester, 'profile-history');
      await tester.pumpAndSettle();
      expect(find.textContaining('ORD-MOI'), findsOneWidget);
      expect(find.text('Chưa có đơn nào'), findsNothing);
      expectNoFlutterError(tester);
    },
  );

  testWidgets(
    'vouchers and history rows count real data and logout hides everything',
    (tester) async {
      setViewport(tester, const Size(390, 844));
      final backend = FakeTableBackend();
      backend.vouchers.addAll([
        _voucher('GIAM20K', 20000),
        _voucher('GIAM50K', 50000),
      ]);
      final hub = _hub(backend);
      await pumpShell(tester, hub, tab: CustomerTab.profile);
      await _signInThroughTheSheet(tester);

      expect(find.text('2 ưu đãi'), findsOneWidget);
      await _tap(tester, 'profile-vouchers');
      expect(find.text('Giảm 20.000đ'), findsOneWidget);
      expect(find.text('Giảm 50.000đ'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await _tap(tester, 'logout');
      await _tap(tester, 'logout-yes');
      expect(find.byKey(const ValueKey('profile-login')), findsOneWidget);
      expect(find.text('Nguyễn Thu Hà'), findsNothing);
      expect(backend.loggedOut, hasLength(1));
      expectNoFlutterError(tester);
    },
  );

  for (final (name, size) in customerViewports) {
    for (final scale in customerTextScales) {
      testWidgets('signed-in Account tab fits at $name, text x$scale', (
        tester,
      ) async {
        setViewport(tester, size, scale: scale);
        final backend = FakeTableBackend()
          ..vouchers.add(_voucher('GIAM20K', 20000));
        final hub = _hub(backend);
        await pumpShell(tester, hub, tab: CustomerTab.profile);
        await _signInThroughTheSheet(tester);
        expect(
          find.byKey(const ValueKey('profile-display-name')),
          findsOneWidget,
        );
        expectNoFlutterError(tester);
        await _tap(tester, 'profile-edit');
        expectNoFlutterError(tester);
      });
    }
  }
}
