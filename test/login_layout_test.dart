import 'package:aicos_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('login survives a collapsed viewport and recovers', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    for (final size in const [
      Size(360, 0),
      Size(360, 30),
      Size(360, 800),
      Size(393, 852),
      Size(430, 932),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(const AicosApp());
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'Viewport: $size');
    }
    expect(find.textContaining('Thu ngân: NV1024'), findsOneWidget);
  });
}
