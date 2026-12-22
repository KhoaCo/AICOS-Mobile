import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/widgets/customer/customer_forgot_password_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

Future<(FakeTableBackend, ValueNotifier<bool?>)> _open(
  WidgetTester tester,
) async {
  setViewport(tester, const Size(390, 844));
  final backend = FakeTableBackend();
  final hub = CustomerHub(repository: backend.repository(), newKey: () => 'k');
  addTearDown(hub.dispose);
  await hub.start();
  final result = ValueNotifier<bool?>(null);
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const ValueKey('open'),
            onPressed: () async =>
                result.value = await showCustomerForgotPassword(
                  context,
                  hub,
                  email: 'khach@aicos.test',
                ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
  return (backend, result);
}

Future<void> _sendCode(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('forgot-send')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the code and a new password change the password', (
    tester,
  ) async {
    final (backend, result) = await _open(tester);
    await _sendCode(tester);
    expect(backend.resetRequests, ['khach@aicos.test']);
    expect(find.byKey(const ValueKey('forgot-hint')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('forgot-code')), '123456');
    await tester.enterText(
      find.byKey(const ValueKey('forgot-password')),
      'Matkhau-789',
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot-confirm')),
      'Matkhau-789',
    );
    await tester.tap(find.byKey(const ValueKey('forgot-submit')));
    await tester.pumpAndSettle();

    expect(backend.resetPasswords, ['Matkhau-789']);
    expect(result.value, isTrue);
  });

  testWidgets('a wrong code keeps the sheet open with a Vietnamese error', (
    tester,
  ) async {
    final (backend, result) = await _open(tester);
    await _sendCode(tester);
    await tester.enterText(find.byKey(const ValueKey('forgot-code')), '000000');
    await tester.enterText(
      find.byKey(const ValueKey('forgot-password')),
      'Matkhau-789',
    );
    await tester.enterText(
      find.byKey(const ValueKey('forgot-confirm')),
      'Matkhau-789',
    );
    await tester.tap(find.byKey(const ValueKey('forgot-submit')));
    await tester.pumpAndSettle();

    expect(find.textContaining('không đúng hoặc đã hết hạn'), findsOneWidget);
    expect(backend.resetPasswords, isEmpty);
    expect(result.value, isNull);
  });

  testWidgets('a weak or unmatched password is refused before asking', (
    tester,
  ) async {
    final (backend, _) = await _open(tester);
    await _sendCode(tester);
    await tester.enterText(find.byKey(const ValueKey('forgot-code')), '123456');
    await tester.enterText(
      find.byKey(const ValueKey('forgot-password')),
      'abc',
    );
    await tester.enterText(find.byKey(const ValueKey('forgot-confirm')), 'abd');
    await tester.tap(find.byKey(const ValueKey('forgot-submit')));
    await tester.pumpAndSettle();

    expect(find.text('Mật khẩu cần ít nhất 8 ký tự.'), findsOneWidget);
    expect(find.text('Mật khẩu nhập lại chưa khớp.'), findsOneWidget);
    expect(backend.resetPasswords, isEmpty);
  });

  testWidgets('the code can be mailed again only after the wait', (
    tester,
  ) async {
    final (backend, _) = await _open(tester);
    await _sendCode(tester);
    expect(find.textContaining('Gửi lại mã sau'), findsOneWidget);
    await tester.pump(const Duration(seconds: 61));
    await tester.tap(find.byKey(const ValueKey('forgot-resend')));
    await tester.pumpAndSettle();
    expect(backend.resetRequests, hasLength(2));
  });
}
