import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/widgets/customer/customer_register_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// The sign-up sheet has two steps: the form, then the 6-digit code mailed to the address.

Future<(FakeTableBackend, CustomerHub, ValueNotifier<bool?>)> _open(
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
                result.value = await showCustomerRegister(context, hub),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
  return (backend, hub, result);
}

Future<void> _fillForm(WidgetTester tester) async {
  await tester.enterText(find.byKey(const ValueKey('register-name')), 'Lê Mới');
  await tester.enterText(
    find.byKey(const ValueKey('register-email')),
    'moi@aicos.test',
  );
  await tester.enterText(
    find.byKey(const ValueKey('register-password')),
    'Matkhau-789',
  );
  await tester.enterText(
    find.byKey(const ValueKey('register-confirm')),
    'Matkhau-789',
  );
  await tester.ensureVisible(find.byKey(const ValueKey('register-submit')));
  await tester.tap(find.byKey(const ValueKey('register-submit')));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the form leads to the code step, and the right code signs in', (
    tester,
  ) async {
    final (backend, hub, result) = await _open(tester);
    await _fillForm(tester);

    expect(find.text('Xác thực email'), findsOneWidget);
    expect(
      tester
          .widget<Text>(find.byKey(const ValueKey('register-code-hint')))
          .data,
      allOf(contains('moi@aicos.test'), contains('10 phút')),
    );
    expect(find.byKey(const ValueKey('register-password')), findsNothing);
    expect(hub.context.identity, isNull);

    await tester.enterText(
      find.byKey(const ValueKey('register-code')),
      '123456',
    );
    await tester.tap(find.byKey(const ValueKey('register-verify')));
    await tester.pumpAndSettle();

    expect(result.value, isTrue);
    expect(hub.context.identity, isNotNull);
    expect(backend.requestsTo('/auth/register/verify'), hasLength(1));
  });

  testWidgets('a wrong code shows the Vietnamese error and stays on the step', (
    tester,
  ) async {
    final (_, hub, result) = await _open(tester);
    await _fillForm(tester);

    await tester.enterText(
      find.byKey(const ValueKey('register-code')),
      '111111',
    );
    await tester.tap(find.byKey(const ValueKey('register-verify')));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Mã xác thực không đúng hoặc đã hết hạn'),
      findsOneWidget,
    );
    expect(result.value, isNull);
    expect(hub.context.identity, isNull);

    // leave the step so its timer ends with the test
    await tester.tap(find.byKey(const ValueKey('register-edit')));
    await tester.pumpAndSettle();
  });

  testWidgets('a code that is not 6 digits is refused before any request', (
    tester,
  ) async {
    final (backend, _, _) = await _open(tester);
    await _fillForm(tester);

    await tester.enterText(find.byKey(const ValueKey('register-code')), '12');
    await tester.tap(find.byKey(const ValueKey('register-verify')));
    await tester.pumpAndSettle();

    expect(find.textContaining('6 chữ số'), findsWidgets);
    expect(backend.requestsTo('/auth/register/verify'), isEmpty);

    await tester.tap(find.byKey(const ValueKey('register-edit')));
    await tester.pumpAndSettle();
  });

  testWidgets('the resend button waits 60 seconds, then mails another code', (
    tester,
  ) async {
    final (backend, _, _) = await _open(tester);
    await _fillForm(tester);

    TextButton resend() => tester.widget<TextButton>(
      find.byKey(const ValueKey('register-resend')),
    );
    expect(resend().onPressed, isNull);
    expect(find.textContaining('Gửi lại mã sau 60 giây'), findsOneWidget);

    await tester.pump(const Duration(seconds: 61));
    expect(resend().onPressed, isNotNull);
    expect(find.text('Gửi lại mã'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('register-resend')));
    await tester.pumpAndSettle(const Duration(seconds: 1));
    expect(backend.requestsTo('/auth/register/resend'), hasLength(1));
    expect(resend().onPressed, isNull);

    await tester.tap(find.byKey(const ValueKey('register-edit')));
    await tester.pumpAndSettle();
  });

  testWidgets('"Sửa thông tin" goes back to the form', (tester) async {
    await _open(tester);
    await _fillForm(tester);

    await tester.tap(find.byKey(const ValueKey('register-edit')));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('register-submit')), findsOneWidget);
  });
}
