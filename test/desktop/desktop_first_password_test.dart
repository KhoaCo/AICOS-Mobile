import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_test_helpers.dart';

/// A server whose account still must set a first password: signing in is refused until it was changed.
class _FirstPasswordGateway implements DesktopAuthGateway {
  bool mustChange = true;
  final changes = <({String account, String current, String next})>[];
  String? refusal;

  @override
  bool get isDemo => false;
  @override
  String get label => 'Máy chủ AICOS';
  @override
  Future<List<DesktopBranch>> branches() async => const [
    DesktopBranch(id: 'b1', name: 'Nguyễn Huệ'),
  ];
  @override
  Future<void> verifyCredentials({
    required String account,
    required String password,
  }) async {
    if (mustChange) {
      throw const PasswordChangeRequiredException(
        MainDesktopAuth.mustChangePasswordMessage,
      );
    }
  }

  @override
  Future<DesktopUser> signIn({
    required String account,
    required String password,
    required String branchId,
  }) async => DesktopUser(
    id: 'u1',
    name: 'Thu ngân mới',
    roleLabel: 'Thu ngân',
    branchId: branchId,
    branchName: 'Nguyễn Huệ',
    workspaces: {DesktopWorkspace.cashier},
  );
  @override
  Future<void> signOut() async {}
  @override
  Future<void> changePassword({
    required String account,
    required String currentPassword,
    required String newPassword,
  }) async {
    if (refusal != null) throw AuthenticationException(refusal!);
    changes.add((
      account: account,
      current: currentPassword,
      next: newPassword,
    ));
    mustChange = false;
  }
}

Future<DesktopSession> _openToChangeForm(
  WidgetTester tester,
  _FirstPasswordGateway gateway,
) async {
  setWindow(tester, const Size(1366, 768));
  final session = DesktopSession(gateway);
  addTearDown(session.dispose);
  await tester.pumpWidget(DesktopApp(session: session));
  await tester.pump();
  await tester.enterText(find.byKey(const Key('login-account')), 'nv.moi');
  await tester.enterText(find.byKey(const Key('login-password')), 'Temp1234');
  await tester.tap(find.byKey(const Key('login-submit')));
  await tester.pumpAndSettle();
  return session;
}

void main() {
  testWidgets(
    'an account that must change its password gets the form instead of an error, and signs in after the change',
    (tester) async {
      final gateway = _FirstPasswordGateway();
      final session = await _openToChangeForm(tester, gateway);
      expect(find.text('Đổi mật khẩu lần đầu'), findsOneWidget);
      expect(find.byKey(const Key('change-new-password')), findsOneWidget);
      expect(find.byKey(const Key('login-submit')), findsNothing);
      expect(find.textContaining('đang bị yêu cầu đổi mật khẩu'), findsNothing);

      await tester.enterText(
        find.byKey(const Key('change-new-password')),
        'Newpass123',
      );
      await tester.enterText(
        find.byKey(const Key('change-confirm-password')),
        'Newpass123',
      );
      await tester.tap(find.byKey(const Key('change-submit')));
      await tester.pumpAndSettle();

      expect(gateway.changes, hasLength(1));
      expect(gateway.changes.single.account, 'nv.moi');
      expect(gateway.changes.single.current, 'Temp1234');
      expect(gateway.changes.single.next, 'Newpass123');
      expect(session.signedIn, isTrue);
      expect(find.byKey(const Key('desktop-user')), findsOneWidget);
    },
  );

  testWidgets(
    'a weak, mismatching or unchanged new password is refused before anything is sent',
    (tester) async {
      final gateway = _FirstPasswordGateway();
      await _openToChangeForm(tester, gateway);

      Future<void> submit(String next, String again) async {
        await tester.enterText(
          find.byKey(const Key('change-new-password')),
          next,
        );
        await tester.enterText(
          find.byKey(const Key('change-confirm-password')),
          again,
        );
        await tester.tap(find.byKey(const Key('change-submit')));
        await tester.pumpAndSettle();
      }

      await submit('abc1', 'abc1');
      expect(find.textContaining('từ 8 đến 100 ký tự'), findsOneWidget);
      await submit('abcdefghij', 'abcdefghij');
      expect(
        find.text('Mật khẩu mới cần có chữ cái và chữ số.'),
        findsOneWidget,
      );
      await submit('Newpass123', 'Newpass124');
      expect(find.textContaining('chưa giống nhau'), findsOneWidget);
      await submit('Temp1234', 'Temp1234');
      expect(find.textContaining('khác mật khẩu cũ'), findsOneWidget);
      expect(gateway.changes, isEmpty);
    },
  );

  testWidgets(
    'a refused change keeps the form and says why; going back returns to sign-in',
    (tester) async {
      final gateway = _FirstPasswordGateway()
        ..refusal = 'Mật khẩu hiện tại không đúng.';
      await _openToChangeForm(tester, gateway);
      await tester.enterText(
        find.byKey(const Key('change-new-password')),
        'Newpass123',
      );
      await tester.enterText(
        find.byKey(const Key('change-confirm-password')),
        'Newpass123',
      );
      await tester.tap(find.byKey(const Key('change-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Mật khẩu hiện tại không đúng.'), findsOneWidget);
      expect(find.byKey(const Key('change-new-password')), findsOneWidget);

      await tester.tap(find.byKey(const Key('change-cancel')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('login-submit')), findsOneWidget);
      expect(find.byKey(const Key('change-new-password')), findsNothing);
    },
  );
}
