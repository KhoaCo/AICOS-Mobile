import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/services/customer/phone_otp_service.dart';
import 'package:aicos_mobile/widgets/customer/customer_login_sheet.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// Phone number + SMS code sign-in against the fake Backend; Firebase is replaced by [_FakeOtp], so no SMS is sent.

class _FakeOtp implements PhoneOtpService {
  final sentTo = <String>[];

  @override
  bool get available => true;

  @override
  Future<PhoneCodeSent> sendCode(String e164, {int? resendToken}) async {
    sentTo.add(e164);
    return const PhoneCodeSent(verificationId: 'ver-1', resendToken: 7);
  }

  @override
  Future<String> confirm(String verificationId, String code) async {
    if (code != '123456') {
      throw const CustomerApiException('Mã OTP chưa đúng.');
    }
    return FakeTableBackend.phoneToken;
  }
}

Future<void> _tap(WidgetTester tester, String key) async {
  final target = find.byKey(ValueKey(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  test('toE164Vn accepts the usual ways of typing a Vietnamese mobile', () {
    expect(toE164Vn('0912 345 678'), '+84912345678');
    expect(toE164Vn('912345678'), '+84912345678');
    expect(toE164Vn('+84 912 345 678'), '+84912345678');
    expect(toE164Vn('84912345678'), '+84912345678');
    expect(toE164Vn('0212345678'), isNull);
    expect(toE164Vn('12345'), isNull);
  });

  testWidgets('a guest signs in with a phone number and the SMS code', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final backend = FakeTableBackend();
    var n = 0;
    final hub = CustomerHub(
      repository: backend.repository(),
      newKey: () => 'op-phone-${++n}',
    );
    addTearDown(() => hub.repository.watchSession(null));
    final otp = _FakeOtp();
    await pumpShell(tester, hub, tab: CustomerTab.profile);

    final context = tester.element(find.byType(CustomerScope).first);
    showCustomerLogin(context, hub, otp: otp);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('login-email')), findsNothing);
    await tester.enterText(find.byKey(const ValueKey('login-phone')), '123');
    await _tap(tester, 'login-send-otp');
    expect(find.textContaining('chưa hợp lệ'), findsOneWidget);
    expect(otp.sentTo, isEmpty);

    await tester.enterText(
      find.byKey(const ValueKey('login-phone')),
      '0912 345 678',
    );
    await _tap(tester, 'login-send-otp');
    expect(otp.sentTo, ['+84912345678']);
    expect(find.text('Mã OTP đã gửi tới 0912 345 678'), findsOneWidget);
    expect(find.textContaining('Gửi lại mã sau'), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('login-otp')), '000000');
    await tester.pumpAndSettle();
    expect(find.text('Mã OTP chưa đúng.'), findsOneWidget);
    expect(backend.requestsTo('/auth/phone'), isEmpty);

    await tester.enterText(find.byKey(const ValueKey('login-otp')), '123456');
    await tester.pumpAndSettle();
    expect(backend.requestsTo('/auth/phone'), hasLength(1));
    expect(hub.context.identity, isNotNull);
    expect(find.byKey(const ValueKey('login-otp')), findsNothing);

    // Let the resend countdown finish so no timer outlives the test.
    await tester.pump(const Duration(seconds: 61));
    expectNoFlutterError(tester);
  });

  testWidgets('email sign-in is hidden while phone sign-in works', (
    tester,
  ) async {
    setViewport(tester, const Size(390, 844));
    final backend = FakeTableBackend();
    final hub = CustomerHub(
      repository: backend.repository(),
      newKey: () => 'k',
    );
    addTearDown(() => hub.repository.watchSession(null));
    await pumpShell(tester, hub, tab: CustomerTab.profile);

    final context = tester.element(find.byType(CustomerScope).first);
    showCustomerLogin(context, hub, otp: _FakeOtp());
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('login-phone')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-switch-method')), findsNothing);
    expect(find.byKey(const ValueKey('login-email')), findsNothing);
    expect(find.text('Đăng nhập bằng email'), findsNothing);
  });

  testWidgets('AICOS_EMAIL_LOGIN brings the email form back', (tester) async {
    setViewport(tester, const Size(390, 844));
    final backend = FakeTableBackend();
    final hub = CustomerHub(
      repository: backend.repository(),
      newKey: () => 'k',
    );
    addTearDown(() => hub.repository.watchSession(null));
    await pumpShell(tester, hub, tab: CustomerTab.profile);

    final context = tester.element(find.byType(CustomerScope).first);
    showCustomerLogin(context, hub, otp: _FakeOtp(), emailLogin: true);
    await tester.pumpAndSettle();
    await _tap(tester, 'login-switch-method');

    expect(find.byKey(const ValueKey('login-email')), findsOneWidget);
    expect(find.byKey(const ValueKey('login-phone')), findsNothing);
    expect(find.text('Đăng nhập bằng số điện thoại'), findsOneWidget);
  });
}
