import 'dart:async';
import 'dart:convert';

import 'package:aicos_mobile/models/authentication_models.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_order_cancellation_repository.dart';
import 'package:aicos_mobile/repositories/main_session_discount_repository.dart';
import 'package:aicos_mobile/screens/main_order_cancellation_screen.dart';
import 'package:aicos_mobile/screens/main_session_discount_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'order_cancellation_test.dart' show CancelApi;
import 'session_discount_test.dart' show DiscountApi;
import 'table_transfer_split_test.dart' show identity, reply;
import 'main_identity_repository_test.dart' show authResponse, userJson;

void main() {
  test(
    'GET after lost cancellation ACK does not replace the original command',
    () async {
      final api = CancelApi()..loseAck = true;
      final repo = await api.repository();
      await repo.refresh();
      await expectLater(
        repo.cancel('Khách đổi ý'),
        throwsA(isA<MainBackendException>()),
      );
      await repo.refresh();
      expect(repo.uncertain, isTrue);
      await repo.retry();
      expect(api.writes, hasLength(2));
      expect(api.writes.map((r) => r.url.path).toSet(), {
        '/api/v1/orders/order-id/cancellation',
      });
      expect(api.writes.map((r) => r.body).toSet(), hasLength(1));
      expect(
        api.writes.map((r) => r.headers['Idempotency-Key']).toSet(),
        hasLength(1),
      );
    },
  );

  test(
    'known cancellation ACK survives failed GET and retries by operation ID',
    () async {
      final api = CancelApi();
      var reads = 0;
      final operations = MainOperationsRepository(
        await identity((request) async {
          if (request.method == 'GET' && ++reads == 2) {
            throw TimeoutException('Read response lost');
          }
          return api.handle(request);
        }),
      );
      final repo = operations.orderCancellation(
        'order-id',
        'session-1',
        'branch-id',
      );
      await repo.refresh();
      await expectLater(
        repo.cancel('Khách đổi ý'),
        throwsA(isA<MainBackendException>()),
      );
      expect(repo.view, isNull);
      expect(repo.uncertain, isFalse);
      expect(repo.canRetry, isTrue);
      expect(
        identical(
          operations.orderCancellation('order-id', 'session-1', 'branch-id'),
          repo,
        ),
        isTrue,
      );
      await repo.retry();
      expect(api.writes.last.url.path, endsWith('/operation-id/retry'));
      expect(repo.view!.operation!.state, 'COMPLETED');
      expect(api.writes, hasLength(2));
    },
  );

  test(
    'foreign active operation cannot replace an acknowledged cancellation',
    () async {
      final api = CancelApi();
      var foreign = false;
      final operations = MainOperationsRepository(
        await identity((request) async {
          if (request.method == 'GET' && foreign) {
            return reply(
              api.view()
                ..['operation'] = (api.operation()..['id'] = 'unrelated'),
            );
          }
          return api.handle(request);
        }),
      );
      final repo = operations.orderCancellation(
        'order-id',
        'session-1',
        'branch-id',
      );
      await repo.refresh();
      await repo.cancel('Khách đổi ý');
      foreign = true;
      await expectLater(repo.refresh(), throwsFormatException);
      expect(repo.view, isNull);
      expect(repo.canRetry, isTrue);
      foreign = false;
      await repo.retry();
      expect(api.writes.last.url.path, endsWith('/operation-id/retry'));
      expect(repo.view!.operation!.state, 'COMPLETED');
    },
  );

  test('terminal cancellation cannot regress to an active state', () async {
    final api = CancelApi()..state = 'COMPLETED';
    final repo = await api.repository();
    await repo.refresh();
    api.state = 'QUEUED';
    await expectLater(repo.refresh(), throwsFormatException);
    expect(repo.view, isNull);
    expect(repo.canRetry, isFalse);
    expect(api.writes, isEmpty);
  });

  // T3: a brand-new repository has no in-memory key/body, exactly like a killed
  // process. `api` keeps the server state. Mock server, not a device kill.
  group('app kill (fresh repositories over the same server state)', () {
    test('kill before send leaves nothing to resume or replay', () async {
      final api = CancelApi();
      final first = await api.repository();
      await first.refresh();
      final restarted = await api.repository();
      await restarted.refresh();
      expect(restarted.uncertain, isFalse);
      expect(restarted.view!.canRequest, isTrue);
      expect(api.writes, isEmpty);
      await restarted.cancel('Khách đổi ý');
      expect(api.writes, hasLength(1));
    });

    test(
      'cancellation committed before ACK is found by GET and never re-created',
      () async {
        final api = CancelApi()..loseAck = true;
        final first = await api.repository();
        await first.refresh();
        await expectLater(
          first.cancel('Khách đổi ý'),
          throwsA(isA<MainBackendException>()),
        );
        final restarted = await api.repository();
        await restarted.refresh();
        expect(restarted.uncertain, isFalse);
        expect(restarted.view!.canRequest, isFalse);
        expect(restarted.view!.operation, isNotNull);
        expect(
          () => restarted.cancel('Khách đổi ý lần hai'),
          throwsA(isA<AuthenticationException>()),
        );
        expect(api.writes, hasLength(1));
        await restarted.retry();
        expect(api.writes, hasLength(2));
        expect(
          api.writes.first.url.path,
          '/api/v1/orders/order-id/cancellation',
        );
        expect(api.writes.last.url.path, endsWith('/operation-id/retry'));
        expect(restarted.view!.operation!.state, 'COMPLETED');
      },
    );

    test(
      'discount committed before ACK shows the saved value; next command uses the fresh revision and a new key',
      () async {
        final api = DiscountApi()..lostAck = true;
        final first = await api.repository();
        await first.refresh();
        await expectLater(
          first.save('AMOUNT', 10000, 'Khách thân thiết'),
          throwsA(isA<Object>()),
        );
        final restarted = await api.repository();
        final view = await restarted.refresh();
        expect(restarted.uncertain, isFalse);
        expect(view.revision, 1);
        expect(view.discount, 10000);
        await restarted.save('PERCENT', 5, 'Khách quen');
        expect(api.writes, hasLength(2));
        final second = jsonDecode(api.writes.last.body) as Map<String, dynamic>;
        expect(second['expectedRevision'], 1);
        expect(second['expectedFingerprint'], 'b' * 64);
        expect(
          api.writes.map((r) => r.headers['Idempotency-Key']).toSet(),
          hasLength(2),
        );
      },
    );

    test(
      'a second command while one is in flight is refused locally',
      () async {
        final cancel = CancelApi();
        final cancelRepo = await cancel.repository();
        await cancelRepo.refresh();
        final inFlightCancel = cancelRepo.cancel('Khách đổi ý');
        expect(
          () => cancelRepo.cancel('Khách đổi ý lần hai'),
          throwsA(isA<AuthenticationException>()),
        );
        await inFlightCancel;
        expect(cancel.writes, hasLength(1));

        final discount = DiscountApi();
        final discountRepo = await discount.repository();
        await discountRepo.refresh();
        final inFlightSave = discountRepo.save(
          'AMOUNT',
          10000,
          'Khách thân thiết',
        );
        expect(
          () => discountRepo.save('AMOUNT', 20000, 'Khách thân thiết'),
          throwsA(isA<AuthenticationException>()),
        );
        await inFlightSave;
        expect(discount.writes, hasLength(1));
      },
    );
  });

  test(
    'reopening discount from either route retains the unknown command',
    () async {
      final api = DiscountApi()..lostAck = true;
      final operations = MainOperationsRepository(await identity(api.handle));
      final repo = operations.sessionDiscount('session-1', 'branch-id');
      await repo.refresh();
      await expectLater(
        repo.save('AMOUNT', 10000, 'Khách thân thiết'),
        throwsA(isA<MainBackendException>()),
      );
      final reopened = operations.sessionDiscount('session-1', 'branch-id');
      expect(identical(repo, reopened), isTrue);
      await reopened.refresh();
      expect(reopened.uncertain, isTrue);
      await reopened.retry();
      expect(api.revision, 1);
      expect(api.writes.map((r) => r.body).toSet(), hasLength(1));
      expect(
        api.writes.map((r) => r.headers['Idempotency-Key']).toSet(),
        hasLength(1),
      );
    },
  );

  test(
    'assigned branch prevents cancellation and discount requests to another branch',
    () async {
      var requests = 0;
      final operations = MainOperationsRepository(
        await identity((_) async {
          requests++;
          return reply({});
        }),
      );
      final cancel = MainOrderCancellationRepository(
        operations,
        'order-id',
        'session-1',
        'other-branch',
      );
      final discount = MainSessionDiscountRepository(
        operations,
        'session-1',
        'other-branch',
      );
      await expectLater(
        cancel.refresh(),
        throwsA(isA<AuthenticationException>()),
      );
      await expectLater(
        discount.refresh(),
        throwsA(isA<AuthenticationException>()),
      );
      expect(requests, 0);
    },
  );

  test('another cashier cannot recover the previous actor command', () async {
    final cancelApi = CancelApi()..loseAck = true;
    final discountApi = DiscountApi()..lostAck = true;
    var actor = 'cashier-a';
    final auth = MainIdentityRepository(
      MainBackendClient(
        baseUrl: Uri.parse('https://gateway.example.test'),
        client: MockClient((request) async {
          if (request.url.path.endsWith('/login')) {
            return reply({
              ...jsonDecode(authResponse().body) as Map<String, dynamic>,
              'user': {...userJson(), 'id': actor},
            });
          }
          return request.url.path.endsWith('/manual-discount')
              ? discountApi.handle(request)
              : cancelApi.handle(request);
        }),
      ),
    );
    await auth.login('cashier-a', 'test-only');
    final operations = MainOperationsRepository(auth);
    final cancel = operations.orderCancellation(
      'order-id',
      'session-1',
      'branch-id',
    );
    final discount = operations.sessionDiscount('session-1', 'branch-id');
    await cancel.refresh();
    await discount.refresh();
    await expectLater(
      cancel.cancel('Khách đổi ý'),
      throwsA(isA<MainBackendException>()),
    );
    await expectLater(
      discount.save('AMOUNT', 10000, 'Khách thân thiết'),
      throwsA(isA<MainBackendException>()),
    );
    actor = 'cashier-b';
    await auth.login('cashier-b', 'test-only');
    await expectLater(cancel.retry(), throwsA(isA<AuthenticationException>()));
    await expectLater(
      discount.retry(),
      throwsA(isA<AuthenticationException>()),
    );
    expect(
      identical(
        operations.orderCancellation('order-id', 'session-1', 'branch-id'),
        cancel,
      ),
      isFalse,
    );
    expect(
      identical(operations.sessionDiscount('session-1', 'branch-id'), discount),
      isFalse,
    );
    expect(cancelApi.writes, hasLength(1));
    expect(discountApi.writes, hasLength(1));
    actor = 'cashier-a';
    await auth.login('cashier-a', 'test-only');
    expect(
      identical(
        operations.orderCancellation('order-id', 'session-1', 'branch-id'),
        cancel,
      ),
      isTrue,
    );
    expect(
      identical(operations.sessionDiscount('session-1', 'branch-id'), discount),
      isTrue,
    );
    await cancel.retry();
    await discount.retry();
    expect(cancelApi.writes, hasLength(2));
    expect(discountApi.revision, 1);
  });

  testWidgets('cancellation back preserves input until explicit discard', (
    tester,
  ) async {
    final api = CancelApi();
    final repo = await api.repository();
    await _open(tester, MainOrderCancellationScreen(repository: repo));
    await tester.enterText(find.byType(TextField), 'Khách đổi ý');
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Bỏ thay đổi chưa lưu?'), findsOneWidget);
    await tester.tap(find.text('Ở lại'));
    await tester.pumpAndSettle();
    expect(find.text('Khách đổi ý'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bỏ thay đổi và thoát'));
    await tester.pumpAndSettle();
    expect(find.text('Mở thao tác'), findsOneWidget);
    expect(api.writes, isEmpty);
  });

  testWidgets(
    'unknown cancellation warns on exit and can reopen the same request',
    (tester) async {
      final api = CancelApi()..loseAck = true;
      final operations = MainOperationsRepository(await identity(api.handle));
      final repo = operations.orderCancellation(
        'order-id',
        'session-1',
        'branch-id',
      );
      await _open(tester, MainOrderCancellationScreen(repository: repo));
      await tester.enterText(find.byType(TextField), 'Khách đổi ý');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yêu cầu hủy đơn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Yêu cầu hủy'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text('Kết quả chưa xác minh'), findsOneWidget);
      await tester.tap(find.text('Đóng và kiểm tra sau'));
      await tester.pumpAndSettle();
      expect(api.writes, hasLength(1));
      await tester.tap(find.text('Mở thao tác'));
      await tester.pumpAndSettle();
      expect(repo.uncertain, isTrue);
      await tester.ensureVisible(find.text('Kiểm tra / tiếp tục yêu cầu cũ'));
      await tester.tap(find.text('Kiểm tra / tiếp tục yêu cầu cũ'));
      await tester.pumpAndSettle();
      expect(api.writes, hasLength(2));
      expect(
        api.writes.map((r) => r.headers['Idempotency-Key']).toSet(),
        hasLength(1),
      );
    },
  );

  testWidgets(
    'discount reload requires discard and then resets the form from hệ thống',
    (tester) async {
      final api = DiscountApi();
      final repo = await api.repository();
      await _open(tester, MainSessionDiscountScreen(repository: repo));
      await tester.enterText(find.byType(TextFormField).first, '10000');
      await tester.pumpAndSettle();
      // The form grew with quick picks; the list is lazy, so scroll to the button.
      // The text fields also contain Scrollables; the screen's list is the first.
      final list = find.byType(Scrollable).first;
      await tester.scrollUntilVisible(
        find.text('Tải lại từ hệ thống'),
        200,
        scrollable: list,
      );
      await tester.tap(find.text('Tải lại từ hệ thống'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ở lại'));
      await tester.pumpAndSettle();
      expect(find.text('10000'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Tải lại từ hệ thống'),
        200,
        scrollable: list,
      );
      await tester.tap(find.text('Tải lại từ hệ thống'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bỏ thay đổi và tải lại'));
      await tester.pumpAndSettle();
      expect(find.text('10000'), findsNothing);
      expect(api.writes, isEmpty);
      expect(tester.takeException(), isNull);
    },
  );
}

Future<void> _open(WidgetTester tester, Widget screen) async {
  await tester.binding.setSurfaceSize(const Size(393, 1000));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.push<void>(
              context,
              MaterialPageRoute(builder: (_) => screen),
            ),
            child: const Text('Mở thao tác'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở thao tác'));
  await tester.pumpAndSettle();
}
