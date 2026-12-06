import 'dart:ui';

import 'package:aicos_mobile/desktop/demo/demo_kitchen.dart';
import 'package:aicos_mobile/desktop/desktop_app.dart';
import 'package:aicos_mobile/desktop/desktop_auth.dart';
import 'package:aicos_mobile/desktop/desktop_session.dart';
import 'package:aicos_mobile/desktop/desktop_workbench.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Window sizes of the plan's acceptance matrix (logical pixels).
const windowSizes = <String, Size>{
  '640x480': Size(640, 480),
  '1024x768': Size(1024, 768),
  '1280x720': Size(1280, 720),
  '1366x768': Size(1366, 768),
  '1920x1080': Size(1920, 1080),
};

/// Sets the window size and the text scale, and puts both back when the test ends.
void setWindow(WidgetTester tester, Size size, {double textScale = 1.0}) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    tester.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

Future<DesktopSession> signedIn(
  String account, {
  String branchId = 'demo-q1',
}) async {
  final session = DesktopSession(const DemoDesktopAuth());
  final ok = await session.signIn(
    account: account,
    password: DesktopDemoAccounts.password,
    branchId: branchId,
  );
  expect(ok, isTrue);
  return session;
}

/// Pumps the app for a Demo user. [kitchen] lets a test see or change the kitchen the workspaces share.
Future<DesktopSession> pumpDesktop(
  WidgetTester tester, {
  String account = DesktopDemoAccounts.manager,
  DemoKitchen? kitchen,
  List<DesktopWorkbench>? workbenches,
}) async {
  final session = await signedIn(account);
  addTearDown(session.dispose);
  await tester.pumpWidget(
    DesktopApp(
      session: session,
      workbenchFor: (user) {
        final bench = DesktopWorkbench.demo(user, kitchen: kitchen);
        workbenches?.add(bench);
        return bench;
      },
    ),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 50));
  return session;
}
