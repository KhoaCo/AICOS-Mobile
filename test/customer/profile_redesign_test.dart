import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/customer/customer_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'customer_test_support.dart';

/// The account tab: a dark header with the avatar and the name, a sign-in card that rides over it, and grouped shortcut rows that
/// really lead somewhere.
void main() {
  Future<void> openProfile(WidgetTester tester) async {
    setViewport(tester, const Size(390, 844));
    await pumpShell(tester, newTestHub(), tab: CustomerTab.profile);
  }

  testWidgets('a guest sees the header, the sign-in card and the groups', (
    tester,
  ) async {
    await openProfile(tester);
    expect(find.text('Tài khoản'), findsWidgets); // header title and tab
    expect(find.text('Khách chưa đăng nhập'), findsOneWidget);
    expect(find.text('Đăng nhập để mở khóa quyền lợi'), findsOneWidget);
    expect(find.byKey(const ValueKey('profile-login')), findsOneWidget);
    expect(find.text('Tiện ích nhanh'), findsOneWidget);
    expect(find.text('Hỗ trợ & Cài đặt'), findsOneWidget);
    // No personal groups before signing in.
    expect(find.text('Quyền lợi của tôi'), findsNothing);
    expect(find.byKey(const ValueKey('logout')), findsNothing);
  });

  testWidgets('the shortcuts lead to the scan tab and to the AI chat', (
    tester,
  ) async {
    await openProfile(tester);
    // The AI button floats over the page on every tab but the scan tab.
    expect(find.byKey(const ValueKey('ai-chat-fab')), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('profile-ai')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('profile-ai')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ai-chat-input')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('ai-chat-close')));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Quét QR gọi món tại bàn'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quét QR gọi món tại bàn'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('ai-chat-fab')), findsNothing);
  });

  testWidgets(
    'a signed-in customer sees a masked phone, the three numbers and the grouped rows',
    (tester) async {
      await openProfile(tester);
      await tester.ensureVisible(find.byKey(const ValueKey('profile-login')));
      await tester.tap(find.byKey(const ValueKey('profile-login')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('login-fill-demo')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('login-submit')));
      await tester.pumpAndSettle();

      // The number is shown without its middle, never in full.
      expect(find.textContaining('••••'), findsOneWidget);
      expect(find.text('0900 000 111'), findsNothing);
      expect(
        find.byKey(const ValueKey('profile-stat-vouchers')),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('profile-stat-orders')), findsOneWidget);
      expect(find.byKey(const ValueKey('profile-stat-points')), findsOneWidget);
      expect(find.text('Tài khoản & Tiện ích'), findsOneWidget);
      expect(find.text('Thông tin cá nhân'), findsOneWidget);
      expect(find.text('Hỗ trợ & Cài đặt'), findsOneWidget);
      // Sign out is the last row of the support group, in the error colour.
      final logout = find.byKey(const ValueKey('logout'));
      await tester.ensureVisible(logout);
      expect(
        tester
            .widget<Text>(
              find.descendant(of: logout, matching: find.text('Đăng xuất')),
            )
            .style
            ?.color,
        AppColors.error,
      );
      expectNoFlutterError(tester);
    },
  );
}
