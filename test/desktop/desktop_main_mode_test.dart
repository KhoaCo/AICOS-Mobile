import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/widgets/desktop/aicos_logo_on_dark.dart';
import 'package:aicos_mobile/widgets/desktop/brand_logo.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_test_helpers.dart';

/// Stands in for the Main API sign-in: it succeeds, so the test can look at what the app shows for a server session.
class _MainGateway implements DesktopAuthGateway {
  _MainGateway(this.workspaces);
  final Set<DesktopWorkspace> workspaces;
  int signOuts = 0;
  DesktopBrand? brand;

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
  }) async {}
  @override
  Future<DesktopUser> signIn({
    required String account,
    required String password,
    required String branchId,
  }) async => DesktopUser(
    id: 'u1',
    name: 'Nhân viên thật',
    roleLabel: 'Quản lý chi nhánh',
    branchId: branchId,
    branchName: 'Nguyễn Huệ',
    workspaces: workspaces,
    brand: brand,
  );
  @override
  Future<void> signOut() async => signOuts++;
  @override
  Future<void> changePassword({
    required String account,
    required String currentPassword,
    required String newPassword,
  }) async {}
}

Future<DesktopSession> _pump(WidgetTester tester, _MainGateway gateway) async {
  final session = DesktopSession(gateway);
  addTearDown(session.dispose);
  await session.signIn(account: 'a', password: 'b', branchId: 'b1');
  await tester.pumpWidget(DesktopApp(session: session));
  await tester.pump();
  await tester.pump();
  return session;
}

void main() {
  testWidgets(
    'a server session never shows Demo data: each workspace says it is not connected yet',
    (tester) async {
      setWindow(tester, const Size(1366, 768));
      final session = await _pump(
        tester,
        _MainGateway({...DesktopWorkspace.values}),
      );
      expect(find.textContaining('chưa nối API thật'), findsOneWidget);
      expect(find.byKey(const Key('pos-table-S01')), findsNothing);
      expect(find.text('MÁY CHỦ'), findsOneWidget);
      expect(find.text('DEMO'), findsNothing);

      await tester.tap(find.byKey(const Key('desktop-nav-barista')));
      await tester.pump();
      expect(session.workspace, DesktopWorkspace.barista);
      expect(find.textContaining('Pha chế chưa nối API thật'), findsOneWidget);
      expect(find.byKey(const Key('kds-ticket-BK-2041')), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'the sidebar shows the logo and name of the brand; a brand without a logo keeps the AICOS artwork with its name',
    (tester) async {
      setWindow(tester, const Size(1366, 768));
      final gateway = _MainGateway({DesktopWorkspace.cashier})
        ..brand = const DesktopBrand(
          name: 'Cà phê Nhà',
          logo:
              'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
        );
      await _pump(tester, gateway);
      expect(find.byKey(const Key('brand-logo')), findsOneWidget);
      expect(find.text('Cà phê Nhà'), findsOneWidget);
      expect(find.text('Smart Coffee Chain'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a brand without a logo keeps the AICOS artwork', (tester) async {
    setWindow(tester, const Size(1366, 768));
    final gateway = _MainGateway({DesktopWorkspace.cashier})
      ..brand = const DesktopBrand(name: 'Chú bảy');
    await _pump(tester, gateway);
    expect(find.byKey(const Key('brand-logo')), findsNothing);
    expect(find.byType(AicosLogoOnDark), findsOneWidget);
    expect(find.text('Chú bảy'), findsOneWidget);
  });

  test('only a picture saved as a data link is read; a link or SVG is not', () {
    expect(
      BrandLogo.pictureOf(
        'data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
      ),
      isNotNull,
    );
    expect(BrandLogo.pictureOf('https://example.com/logo.png'), isNull);
    expect(BrandLogo.pictureOf('data:image/svg+xml;base64,PHN2Zy8+'), isNull);
    expect(BrandLogo.pictureOf('data:image/png;base64,***'), isNull);
    expect(BrandLogo.pictureOf(null), isNull);
  });

  testWidgets('a server cashier is offered only the Cashier workspace', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    await _pump(tester, _MainGateway({DesktopWorkspace.cashier}));
    expect(find.byKey(const Key('desktop-nav-cashier')), findsOneWidget);
    expect(find.byKey(const Key('desktop-nav-barista')), findsNothing);
  });

  testWidgets(
    'when the hệ thống ends the session the workspace disappears and sign-in explains why',
    (tester) async {
      setWindow(tester, const Size(1366, 768));
      final session = await _pump(
        tester,
        _MainGateway({DesktopWorkspace.cashier}),
      );
      expect(find.byKey(const Key('desktop-user')), findsOneWidget);

      session.expire();
      await tester.pump();
      await tester.pump();
      expect(find.byKey(const Key('desktop-user')), findsNothing);
      expect(find.byKey(const Key('login-submit')), findsOneWidget);
      expect(find.textContaining('hết hạn'), findsOneWidget);
    },
  );

  testWidgets('sign-out calls the gateway so the token is revoked', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    final gateway = _MainGateway({DesktopWorkspace.cashier});
    await _pump(tester, gateway);
    await tester.tap(find.byKey(const Key('desktop-logout')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng xuất').last);
    await tester.pumpAndSettle();
    expect(gateway.signOuts, 1);
    expect(find.byKey(const Key('login-submit')), findsOneWidget);
  });
}
