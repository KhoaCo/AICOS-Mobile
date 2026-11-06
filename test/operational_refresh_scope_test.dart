import 'dart:async';

import 'package:aicos_mobile/widgets/serving/operational_refresh_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'refresh stops in background, behind another route and after disposal',
    (tester) async {
      var reads = 0;
      var enabled = true;
      final navigator = GlobalKey<NavigatorState>();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpWidget(
        MaterialApp(
          navigatorKey: navigator,
          home: OperationalRefreshScope(
            interval: const Duration(seconds: 2),
            enabled: () => enabled,
            onRefresh: () async {
              reads++;
            },
            child: const Scaffold(body: Text('Operational data')),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      expect(reads, 1);
      enabled = false;
      await tester.pump(const Duration(seconds: 2));
      expect(reads, 1);
      enabled = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump(const Duration(seconds: 2));
      expect(reads, 1);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(reads, 2);
      unawaited(
        navigator.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('Other screen')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(reads, 2);
      navigator.currentState!.pop();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 2));
      expect(reads, 3);
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(seconds: 4));
      expect(reads, 3);
    },
  );

  testWidgets('slow refresh never starts an overlapping request', (
    tester,
  ) async {
    var reads = 0;
    final pending = Completer<void>();
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpWidget(
      MaterialApp(
        home: OperationalRefreshScope(
          interval: const Duration(seconds: 2),
          enabled: () => true,
          onRefresh: () {
            reads++;
            return pending.future;
          },
          child: const SizedBox.shrink(),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 6));
    expect(reads, 1);
    pending.complete();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
