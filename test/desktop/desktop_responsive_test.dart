import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_test_helpers.dart';

/// The plan's matrix: five window sizes times three text scales, for the sign-in and both workspaces. A layout that overflows, throws or
/// loses its main action in any cell fails here. (Windows DPI is a runtime property; logical width is what the layout reads.)
void main() {
  const scales = [1.0, 1.3, 1.6];

  for (final MapEntry(key: name, value: size) in windowSizes.entries) {
    for (final scale in scales) {
      final cell = '$name @${scale}x';

      testWidgets('sign-in $cell', (tester) async {
        setWindow(tester, size, textScale: scale);
        final session = DesktopSession(const DemoDesktopAuth());
        addTearDown(session.dispose);
        await tester.pumpWidget(DesktopApp(session: session));
        await tester.pump();
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('login-submit')), findsOneWidget);
      });

      testWidgets('cashier $cell', (tester) async {
        setWindow(tester, size, textScale: scale);
        await pumpDesktop(tester, account: 'NV1024');
        expect(tester.takeException(), isNull);
        // The total and the two actions are always on screen, even in the shortest window.
        // In a narrow window they sit in the cart tab; open it first.
        if (find.byKey(const Key('pos-tab-cart')).evaluate().isNotEmpty) {
          await tester.tap(find.byKey(const Key('pos-tab-cart')));
          await tester.pump();
        }
        expect(tester.takeException(), isNull);
        expect(find.byKey(const Key('pos-cart-total')), findsOneWidget);
        final send = find.byKey(const Key('pos-send-order'));
        expect(send, findsOneWidget);
        final bounds = tester.getRect(send);
        expect(
          bounds.bottom <= size.height + 0.5,
          isTrue,
          reason: 'send is below the window',
        );
        expect(
          bounds.right <= size.width + 0.5,
          isTrue,
          reason: 'send is right of the window',
        );
      });

      testWidgets('barista $cell', (tester) async {
        setWindow(tester, size, textScale: scale);
        await pumpDesktop(tester, account: 'PC3001');
        expect(tester.takeException(), isNull);
        expect(find.textContaining('Hàng chờ pha chế'), findsOneWidget);
        // Selecting a ticket works at every size and shows its detail with the accept action.
        final ticket = find.byKey(const Key('kds-ticket-BK-2041'));
        await tester.ensureVisible(ticket);
        await tester.tap(ticket);
        await tester.pump();
        expect(tester.takeException(), isNull);
        final accept = find.byKey(const Key('kds-accept'));
        expect(accept, findsOneWidget);
        final bounds = tester.getRect(accept);
        expect(
          bounds.bottom <= size.height + 0.5,
          isTrue,
          reason: 'accept is below the window',
        );
      });
    }
  }

  testWidgets('the layout class changes with the window, not the device', (
    tester,
  ) async {
    setWindow(tester, const Size(1366, 768));
    await pumpDesktop(tester);
    // Wide: sidebar with both workspaces, three POS panels.
    expect(find.byKey(const Key('desktop-nav-cashier')), findsOneWidget);
    expect(find.byKey(const Key('pos-table-S01')), findsOneWidget);
    expect(find.byKey(const Key('pos-product-p1')), findsOneWidget);
    expect(find.byKey(const Key('pos-cart-total')), findsOneWidget);

    tester.view.physicalSize = const Size(1024, 768);
    await tester.pump();
    // Medium: no table list, the table is picked from the cart panel.
    expect(find.byKey(const Key('pos-table-S01')), findsNothing);
    expect(find.byKey(const Key('pos-pick-table')), findsOneWidget);

    tester.view.physicalSize = const Size(640, 480);
    await tester.pump();
    // Compact: one panel and tabs; the navigation moves into a drawer.
    expect(find.byKey(const Key('pos-tab-menu')), findsOneWidget);
    expect(find.byKey(const Key('desktop-nav-cashier')), findsNothing);
    expect(find.byTooltip('Open navigation menu'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
