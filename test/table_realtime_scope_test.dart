import 'dart:async';

import 'package:aicos_mobile/services/kitchen_refresh_channel.dart';
import 'package:aicos_mobile/widgets/table_detail/table_realtime_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeChannel implements KitchenRefreshChannel {
  int starts = 0, stops = 0;
  bool fail = false;
  late VoidCallback hint;
  @override
  Future<void> start() async {
    starts++;
    if (fail) throw StateError('offline');
  }

  @override
  Future<void> stop() async {
    stops++;
  }
}

void main() {
  testWidgets('coalesces hints and serializes REST refreshes', (tester) async {
    final channel = FakeChannel();
    var reads = 0;
    final pending = Completer<void>();
    await tester.pumpWidget(
      MaterialApp(
        home: TableRealtimeScope(
          createChannel: (hint) {
            channel.hint = hint;
            return channel;
          },
          enabled: () => true,
          onRefresh: () {
            reads++;
            return pending.future;
          },
          child: const Scaffold(body: Text('Table')),
        ),
      ),
    );
    await tester.pump();
    expect(channel.starts, 1);
    channel.hint();
    channel.hint();
    channel.hint();
    await tester.pump(const Duration(milliseconds: 251));
    expect(reads, 1);
    channel.hint();
    await tester.pump(const Duration(milliseconds: 251));
    expect(reads, 1);
    pending.complete();
    await tester.pump();
    channel.hint();
    await tester.pump(const Duration(milliseconds: 251));
    expect(reads, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(channel.stops, 1);
    channel.hint(); // A late callback must not notify a disposed listener.
    expect(tester.takeException(), isNull);
  });

  testWidgets('offline channel keeps polling and resumes without mutation', (
    tester,
  ) async {
    final channel = FakeChannel()..fail = true;
    var reads = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: TableRealtimeScope(
          createChannel: (hint) {
            channel.hint = hint;
            return channel;
          },
          enabled: () => true,
          onRefresh: () async {
            reads++;
          },
          child: const Scaffold(body: Text('Table')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 15));
    expect(reads, 1);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    expect(channel.stops, 1);
    channel.hint();
    await tester.pump(const Duration(seconds: 16));
    expect(reads, 1);
    channel.fail = false;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    expect(channel.starts, 2);
    expect(reads, 2);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });

  testWidgets('hidden route ignores hints and periodic polling', (
    tester,
  ) async {
    final channel = FakeChannel();
    var reads = 0;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        home: TableRealtimeScope(
          createChannel: (hint) {
            channel.hint = hint;
            return channel;
          },
          enabled: () => true,
          onRefresh: () async {
            reads++;
          },
          child: const Scaffold(body: Text('Table')),
        ),
      ),
    );
    await tester.pump();
    unawaited(
      navigator.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('Cart')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    channel.hint();
    await tester.pump(const Duration(seconds: 16));
    expect(reads, 0);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    channel.hint();
    await tester.pump(const Duration(milliseconds: 251));
    expect(reads, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
  });
}
