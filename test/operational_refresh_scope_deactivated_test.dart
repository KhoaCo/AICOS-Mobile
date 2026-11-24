import 'package:aicos_mobile/widgets/serving/operational_refresh_scope.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A refresh request can arrive while the scope's element is deactivated (removed from one parent and not yet
/// re-attached to another in the same frame). Looking up the route then throws, which showed up as a red screen
/// right after the app was reinstalled over a running copy.
void main() {
  testWidgets(
    'a refresh request while the scope is deactivated is ignored, not thrown',
    (tester) async {
      final trigger = ChangeNotifier();
      addTearDown(trigger.dispose);
      final key = GlobalKey();
      var refreshes = 0;
      final scope = OperationalRefreshScope(
        key: key,
        enabled: () => true,
        refreshTrigger: trigger,
        onRefresh: () async => refreshes++,
        child: const SizedBox(),
      );

      Widget app({required bool moved}) => MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              // Parent A is rebuilt first and gives the scope up; parent B takes it back later in the same frame.
              Container(child: moved ? null : scope),
              Container(
                child: moved
                    ? Column(
                        children: [
                          Builder(
                            builder: (_) {
                              trigger
                                  .notifyListeners(); // arrives while the scope is deactivated
                              return const SizedBox();
                            },
                          ),
                          scope,
                        ],
                      )
                    : null,
              ),
            ],
          ),
        ),
      );

      await tester.pumpWidget(app(moved: false));
      await tester.pumpWidget(app(moved: true));
      expect(tester.takeException(), isNull);
      expect(refreshes, 0, reason: 'a deactivated scope must not refresh');

      // Once it is active again the same trigger works normally.
      trigger.notifyListeners();
      await tester.pump();
      expect(refreshes, 1);
    },
  );
}
