import 'package:aicos_mobile/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'The app starts with a single route, so Back never lands on a missing "/" page',
    (tester) async {
      await tester.pumpWidget(const AicosApp());
      await tester.pump();
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      expect(navigator.canPop(), isFalse);
      expect(find.text('Không tìm thấy màn hình'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    },
  );
}
