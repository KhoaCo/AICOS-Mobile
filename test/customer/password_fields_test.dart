import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/widgets/customer/customer_login_sheet.dart';
import 'package:aicos_mobile/widgets/customer/customer_register_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// A password must reach the Backend exactly as the keys were pressed. A Vietnamese (Telex) keyboard that composes, suggests or capitalises
// changes it silently, and the person can then never sign in again, on this phone or any other.

Future<void> _open(
  WidgetTester tester,
  Future<bool> Function(BuildContext, CustomerHub) show,
) async {
  setViewport(tester, const Size(390, 844));
  final hub = CustomerHub(
    repository: FakeTableBackend().repository(),
    newKey: () => 'op-pw-1',
  );
  addTearDown(() => hub.repository.watchSession(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            key: const ValueKey('open'),
            onPressed: () => show(context, hub),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.byKey(const ValueKey('open')));
  await tester.pumpAndSettle();
}

EditableText _field(WidgetTester tester, String key) => tester.widget(
  find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(EditableText),
  ),
);

void _expectLiteral(EditableText f) {
  expect(f.keyboardType, TextInputType.visiblePassword);
  expect(f.autocorrect, isFalse);
  expect(f.enableSuggestions, isFalse);
  expect(f.enableIMEPersonalizedLearning, isFalse);
  expect(f.textCapitalization, TextCapitalization.none);
}

void _expectAddress(EditableText f) {
  expect(f.keyboardType, TextInputType.emailAddress);
  expect(f.autocorrect, isFalse);
  expect(f.enableSuggestions, isFalse);
  expect(f.textCapitalization, TextCapitalization.none);
}

void main() {
  testWidgets('the sign-in sheet takes the password and email literally', (
    tester,
  ) async {
    await _open(tester, showCustomerLogin);
    _expectLiteral(_field(tester, 'login-password'));
    _expectAddress(_field(tester, 'login-email'));
  });

  testWidgets(
    'the sign-up sheet takes the password, its confirmation and the email literally',
    (tester) async {
      await _open(tester, showCustomerRegister);
      _expectLiteral(_field(tester, 'register-password'));
      _expectLiteral(_field(tester, 'register-confirm'));
      _expectAddress(_field(tester, 'register-email'));
    },
  );
}
