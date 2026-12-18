import 'package:aicos_mobile/controllers/customer/customer_hub.dart';
import 'package:aicos_mobile/models/customer/customer_models.dart';
import 'package:aicos_mobile/services/customer/google_sign_in_service.dart';
import 'package:aicos_mobile/services/customer/phone_otp_service.dart';
import 'package:aicos_mobile/widgets/customer/customer_login_sheet.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';
import 'table_ordering_fixtures.dart';

// Phone number + SMS code sign-in against the fake Backend; Firebase is replaced by [_FakeOtp], so no SMS is sent.

class _FakeOtp implements PhoneOtpService {
  _FakeOtp({this.available = true});
  final sentTo = <String>[];

  @override
  final bool available;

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

/// Stands in for the Google account picker: returns [token] (null = the customer closed the picker).
class _FakeGoogle implements GoogleSignInService {
  _FakeGoogle(this.token);
  final String? token;
  var asked = 0;

  @override
  bool get available => true;

  @override
  Future<String?> idToken() async {
    asked++;
    return token;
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
  test('phone sign-in is off unless the build switches it on', () {
    // The test build has no --dart-define=AICOS_PHONE_LOGIN, so customers get email and Google only.
    expect(PhoneAuthConfig.phoneLogin, isFalse);
    expect(PhoneAuthConfig.configured, isFalse);
    expect(FirebasePhoneOtpService.instance.available, isFalse);
  });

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

  group('Google sign-in', () {
    Future<(FakeTableBackend, CustomerHub)> open(
      WidgetTester tester,
      _FakeGoogle google,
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
      showCustomerLogin(context, hub, otp: _FakeOtp(), google: google);
      await tester.pumpAndSettle();
      return (backend, hub);
    }

    testWidgets('a guest signs in with the Google account they pick', (
      tester,
    ) async {
      final google = _FakeGoogle(FakeTableBackend.googleToken);
      final (backend, hub) = await open(tester, google);
      expect(find.text('Tiếp tục với Google'), findsOneWidget);

      await _tap(tester, 'login-google');
      expect(google.asked, 1);
      expect(backend.requestsTo('/auth/google'), hasLength(1));
      expect(hub.context.identity, isNotNull);
      expect(find.byKey(const ValueKey('login-google')), findsNothing);
    });

    testWidgets('without phone sign-in the email form still offers Google', (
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
      final google = _FakeGoogle(FakeTableBackend.googleToken);
      showCustomerLogin(
        context,
        hub,
        otp: _FakeOtp(available: false),
        google: google,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('login-email')), findsOneWidget);
      expect(find.byKey(const ValueKey('login-phone')), findsNothing);

      await _tap(tester, 'login-google');
      expect(google.asked, 1);
      expect(backend.requestsTo('/auth/google'), hasLength(1));
      expect(hub.context.identity, isNotNull);
    });

    testWidgets('closing the account picker keeps the sheet, no request', (
      tester,
    ) async {
      final google = _FakeGoogle(null);
      final (backend, hub) = await open(tester, google);

      await _tap(tester, 'login-google');
      expect(google.asked, 1);
      expect(backend.requestsTo('/auth/google'), isEmpty);
      expect(hub.context.identity, isNull);
      expect(find.byKey(const ValueKey('login-error')), findsNothing);
      expect(find.byKey(const ValueKey('login-google')), findsOneWidget);
    });

    testWidgets('a token the server refuses shows a message', (tester) async {
      final (_, hub) = await open(tester, _FakeGoogle('forged'));

      await _tap(tester, 'login-google');
      expect(
        find.text('Chưa xác minh được tài khoản Google. Hãy thử lại.'),
        findsOneWidget,
      );
      expect(hub.context.identity, isNull);
    });
  });
}
