import 'dart:ui' as ui;

import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/widgets/aicos_logo.dart';
import 'package:aicos_mobile/widgets/desktop/aicos_logo_on_dark.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'desktop_test_helpers.dart' show setWindow;

void main() {
  const cream = Color(0xFFF6EBDF);

  testWidgets(
    'the logo on the dark sidebar has no white background: the white is transparent, the brown is cream, the orange stays',
    (tester) async {
      final image = await tester.runAsync(() => AicosLogoOnDark.redraw(cream));
      expect(image, isNotNull);
      final bytes = (await tester.runAsync(
        () => image!.toByteData(format: ui.ImageByteFormat.rawRgba),
      ))!;
      int alpha(int i) => bytes.getUint8(i * 4 + 3);
      var transparent = 0, creamPixels = 0, orangePixels = 0;
      for (var i = 0; i < image!.width * image.height; i++) {
        final a = alpha(i);
        final r = bytes.getUint8(i * 4),
            g = bytes.getUint8(i * 4 + 1),
            b = bytes.getUint8(i * 4 + 2);
        if (a < 20) transparent++;
        if (a > 240 &&
            (r - 246).abs() < 12 &&
            (g - 235).abs() < 12 &&
            (b - 223).abs() < 12) {
          creamPixels++;
        }
        if (a > 240 && r > 230 && g > 90 && g < 170 && b < 60) orangePixels++;
      }
      // The four corners are background: fully transparent (not a white tile).
      for (final corner in [
        0,
        image.width - 1,
        (image.height - 1) * image.width,
        image.width * image.height - 1,
      ]) {
        expect(alpha(corner), lessThan(30));
      }
      expect(transparent, greaterThan(image.width * image.height ~/ 5));
      expect(creamPixels, greaterThan(500));
      expect(orangePixels, greaterThan(100));
    },
  );

  group('before sign-in', () {
    Future<void> pumpLogin(WidgetTester tester, Size size) async {
      setWindow(tester, size);
      final session = DesktopSession(const DemoDesktopAuth());
      addTearDown(session.dispose);
      await tester.pumpWidget(DesktopApp(session: session));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
    }

    testWidgets(
      'a wide window shows the brand panel in the sidebar brown with the logo redrawn for it',
      (tester) async {
        await pumpLogin(tester, const Size(1366, 768));
        expect(find.byType(AicosLogoOnDark), findsOneWidget);
        expect(find.byType(AicosLogo), findsNothing);
        expect(find.text('AICOS Quầy'), findsOneWidget);
        expect(find.byKey(const Key('login-submit')), findsOneWidget);
      },
    );

    testWidgets('a narrow window keeps the original logo above the form', (
      tester,
    ) async {
      await pumpLogin(tester, const Size(700, 700));
      expect(find.byType(AicosLogo), findsOneWidget);
      expect(find.byType(AicosLogoOnDark), findsNothing);
    });
  });
}
