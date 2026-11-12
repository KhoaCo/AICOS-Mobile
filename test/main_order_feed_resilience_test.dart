import 'package:aicos_mobile/controllers/main_staff_controller.dart';
import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/models/main_identity.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/widgets/serving/main_orders_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show repository;

MainKitchenTicket ticket() => MainKitchenTicket.fromJson({
  'id': 'ticket-1',
  'orderId': 'order-1',
  'orderCode': 'BK-001',
  'status': 'Pending',
  'totalCups': 1,
  'items': [],
});

class FeedRepository extends MainOperationsRepository {
  FeedRepository()
    : super(repository(MockClient((_) async => jsonResponse({}))));
  Object? ordersFailure, kitchenFailure;
  @override
  Future<List<MainOrder>> orders(
    String branchId, {
    int offset = 0,
    String? tableId,
    String? type,
  }) async {
    if (ordersFailure case final error?) throw error;
    return [MainOrder.fromJson(mainOrder())];
  }

  @override
  Future<List<MainKitchenTicket>> kitchen(String branchId) async {
    if (kitchenFailure case final error?) throw error;
    return [ticket()];
  }
}

void main() {
  test(
    'Kitchen failure does not discard successful orders; retry clears warning',
    () async {
      final repo = FeedRepository()..kitchenFailure = Exception('Kitchen down');
      final state = MainStaffController(repo)..branchId = 'branch-id';
      addTearDown(state.dispose);
      await state.load(2);
      expect(state.orders.single.id, 'order-1');
      expect(state.ordersError, isNull);
      expect(state.kitchenError, isNotNull);
      repo.kitchenFailure = null;
      await state.load(2);
      expect(state.kitchen.single.id, 'ticket-1');
      expect(state.kitchenError, isNull);
      repo.ordersFailure = Exception('Ordering down');
      await state.load(2);
      expect(state.kitchen.single.id, 'ticket-1');
      expect(state.ordersError, isNotNull);
      expect(state.kitchenError, isNull);
    },
  );

  test(
    'expired authentication overrides partial successes and clears both feeds',
    () async {
      final repo = FeedRepository();
      final state = MainStaffController(repo)..branchId = 'branch-id';
      addTearDown(state.dispose);
      await state.load(2);
      repo.kitchenFailure = const SessionExpiredException();
      await state.load(2);
      expect(state.expired, isTrue);
      expect(state.orders, isEmpty);
      expect(state.kitchen, isEmpty);
      expect(state.busy, isFalse);
    },
  );

  testWidgets('stale Kitchen queue remains readable but cannot prepare', (
    tester,
  ) async {
    var retry = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MainOrdersView(
            orders: const [],
            kitchen: [ticket()],
            user: const MainIdentity(
              id: 'barista',
              fullName: 'Pha chế',
              email: 'bar@example.test',
              role: 'Barista',
              tenantId: 'tenant',
              branchId: 'branch-id',
              mustChangePassword: false,
            ),
            ordersError: 'Không tải được đơn',
            kitchenError: 'Quầy Bar chưa cập nhật',
            onRetry: () => retry++,
            onView: (_) {},
            onFilter: (_) {},
            onMore: () {},
            onKitchenStatus: (_, _) => fail('Stale queue cannot mutate'),
            canLoadMore: false,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chưa có đơn hàng phù hợp.'), findsNothing);
    await tester.tap(find.text('Quầy Bar'));
    await tester.pumpAndSettle();
    expect(find.text('BK-001'), findsOneWidget);
    expect(find.text('Bắt đầu pha chế'), findsNothing);
    await tester.tap(find.text('Thử tải lại Quầy Bar'));
    await tester.pumpAndSettle();
    expect(retry, 1);
    expect(tester.takeException(), isNull);
  });
}
