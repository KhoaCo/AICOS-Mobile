import 'package:aicos_mobile/repositories/main_session_bill_repository.dart';
import 'package:aicos_mobile/widgets/billing/no_charge_close_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'session_no_charge_close_test.dart' show NoChargeApi;

// Regression: backing out of the session bill screen disposes the bill repository while the closing screen is still rebuilding (its exit
// animation). A widget built in that window used to crash with "used after being disposed" (red screen on the phone).
void main() {
  test(
    'listening to a disposed bill repository is ignored, not an error',
    () async {
      final operations = await NoChargeApi().operations();
      final repository = MainSessionBillRepository(
        operations,
        'session-1',
        'branch-id',
      );
      var calls = 0;
      repository.dispose();
      expect(() => repository.addListener(() => calls++), returnsNormally);
      expect(() => repository.removeListener(() {}), returnsNormally);
      await repository.refresh(); // already refused once disposed
      expect(calls, 0);
    },
  );

  testWidgets('a card built after the repository was disposed does not crash', (
    tester,
  ) async {
    final operations = await NoChargeApi().operations();
    final repository = MainSessionBillRepository(
      operations,
      'session-1',
      'branch-id',
    );
    repository.dispose();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: NoChargeCloseCard(payments: repository, onClosed: () {}),
        ),
      ),
    );
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
