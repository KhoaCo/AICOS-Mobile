import 'dart:async';
import 'package:aicos_mobile/navigation/cash_precheck_navigation.dart';
import 'package:aicos_mobile/repositories/main_cash_precheck_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_cashier_shift_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'main_identity_repository_test.dart' as identity_fixture;
import 'fixtures/main_operations_fixtures.dart';
import 'main_table_session_upgrade_test.dart';

class PrecheckApi extends TableApi {
  Future<MainOperationsRepository> repository() async {
    final identity = identity_fixture.repository(MockClient(handle));
    await identity.login('cashier', 'test');
    return MainOperationsRepository(identity);
  }

  int reads = 0, responseStatus = 200;
  bool timeout = false;
  @override
  Future<http.Response> handle(http.Request request) async {
    if (request.url.path.endsWith('/cash-precheck')) {
      reads++;
      if (timeout) throw TimeoutException('test timeout');
      return jsonResponse(precheck, responseStatus);
    }
    if (request.url.path.endsWith('/cashier-shifts')) return jsonResponse([]);
    return super.handle(request);
  }
}

void main() {
  for (final state in [
    'NOT_REQUIRED',
    'OPEN',
    'MISSING',
    'CLOSED',
    'UNAVAILABLE',
  ]) {
    test('server shift policy $state is authoritative', () async {
      final api = PrecheckApi();
      api.precheck.addAll({
        'requiresOpenShift': state != 'NOT_REQUIRED',
        'allowed': {'OPEN', 'NOT_REQUIRED'}.contains(state),
        'shiftStatus': state,
        'reasonCode': {'OPEN', 'NOT_REQUIRED'}.contains(state)
            ? 'cashier.allowed'
            : state == 'UNAVAILABLE'
            ? 'cashier.shift_unavailable'
            : 'cashier.open_shift_required',
      });
      final repo = MainCashPrecheckRepository(
        await api.repository(),
        'branch-id',
      );
      final result = await repo.check();
      expect(result.allowed, {'OPEN', 'NOT_REQUIRED'}.contains(state));
      expect(result.needsOpenShift, {'MISSING', 'CLOSED'}.contains(state));
      expect(api.writes, isEmpty);
    });
  }
  for (final failure in [
    'unauthorized',
    'forbidden',
    'timeout',
    'scope',
    'malformed',
  ]) {
    test(
      'precheck $failure cannot allow a Cash form; fresh retry succeeds',
      () async {
        final api = PrecheckApi();
        final repo = MainCashPrecheckRepository(
          await api.repository(),
          'branch-id',
        );
        if (failure == 'unauthorized') api.responseStatus = 401;
        if (failure == 'forbidden') api.responseStatus = 403;
        if (failure == 'timeout') api.timeout = true;
        if (failure == 'scope') api.precheck['branchId'] = 'foreign';
        if (failure == 'malformed') api.precheck['allowed'] = 'true';
        await expectLater(repo.check(), throwsException);
        api.responseStatus = 200;
        api.timeout = false;
        api.precheck.addAll({'branchId': 'branch-id', 'allowed': true});
        if (failure == 'unauthorized') {
          await repo.operations.identity.login('cashier', 'test');
        }
        expect((await repo.check()).allowed, true);
        expect(api.writes, isEmpty);
      },
    );
  }
  testWidgets(
    'missing shift navigates to existing screen, then requires a fresh precheck',
    (tester) async {
      final api = PrecheckApi()
        ..precheck.addAll({
          'allowed': false,
          'requiresOpenShift': true,
          'shiftStatus': 'MISSING',
          'reasonCode': 'cashier.open_shift_required',
        });
      final operations = await api.repository();
      var allowed = false;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => FilledButton(
                onPressed: () async {
                  allowed = await ensureCashPrecheck(
                    context,
                    operations,
                    'branch-id',
                  );
                },
                child: const Text('Cash'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Cash'));
      await tester.pumpAndSettle();
      expect(allowed, false);
      expect(api.writes, isEmpty);
      await tester.tap(find.text('Mở ca thu ngân'));
      await tester.pumpAndSettle();
      expect(find.byType(MainCashierShiftScreen), findsOneWidget);
      api.precheck.addAll({
        'allowed': true,
        'shiftStatus': 'OPEN',
        'reasonCode': 'cashier.allowed',
      });
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(allowed, true);
      expect(api.reads, 2);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
