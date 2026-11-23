import 'dart:io';

import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_order_cancellation_screen.dart';
import 'package:aicos_mobile/screens/main_session_discount_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

/// Sends real HTTP, consumes a committed response, then simulates its loss.
class _LostResponseClient extends http.BaseClient {
  _LostResponseClient(this.inner);
  final http.Client inner;
  (String, String)? drop;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await inner.send(request);
    if (drop == (request.method, request.url.path) &&
        response.statusCode >= 200 &&
        response.statusCode < 300) {
      drop = null;
      await response.stream.drain<void>();
      throw http.ClientException('Test-only response loss after commit');
    }
    return response;
  }

  @override
  void close() => inner.close();
}

void main() {
  final env = Platform.environment;
  testWidgets(
    'real Gateway CRUD UI recovers committed discount and cancellation responses',
    (tester) async {
      final url = Uri.parse(env['AICOS_CRUD_STACK_URL']!);
      expect(url.scheme, 'http');
      expect(url.host, '127.0.0.1');
      expect(url.port, greaterThan(1024));
      expect(url.port, isNot(anyOf(8080, 8081, 5101, 5432)));
      final previous = HttpOverrides.current;
      HttpOverrides.global = null;
      late _LostResponseClient transport;
      try {
        transport = _LostResponseClient(IOClient(HttpClient()));
      } finally {
        HttpOverrides.global = previous;
      }
      addTearDown(transport.close);
      await tester.binding.setSurfaceSize(const Size(393, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final identity = MainIdentityRepository(
        MainBackendClient(baseUrl: url, client: transport),
      );
      final operations = MainOperationsRepository(identity);
      final session = env['AICOS_CRUD_STACK_SESSION']!;
      final branch = env['AICOS_CRUD_STACK_BRANCH']!;
      final order = env['AICOS_CRUD_STACK_ORDER']!;
      await tester.runAsync(
        () => identity.login(
          env['AICOS_CRUD_STACK_LOGIN']!,
          env['AICOS_CRUD_STACK_PASSWORD']!,
          branchId: branch,
        ),
      );
      expect(identity.user!.canOperateCounter, isTrue);
      expect(identity.user!.mustChangePassword, isFalse);

      Future<void> waitFor(bool Function() done) async {
        for (var i = 0; i < 400; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 100)),
          );
          await tester.pump(const Duration(milliseconds: 30));
          if (done()) return;
        }
        fail('CRUD request did not finish; result remains unverified.');
      }

      final discount = operations.sessionDiscount(session, branch);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainSessionDiscountScreen(repository: discount),
        ),
      );
      await waitFor(() => find.byType(TextFormField).evaluate().length == 2);
      expect(discount.view!.subtotal, 70000);
      await tester.enterText(find.byType(TextFormField).first, '7000');
      await tester.enterText(
        find.byType(TextFormField).last,
        'Khách hàng thân thiết',
      );
      await tester.pump();
      transport.drop = (
        'PUT',
        '/api/v1/orders/qr/sessions/$session/manual-discount',
      );
      await tester.ensureVisible(find.text('Lưu giảm giá'));
      await tester.tap(find.text('Lưu giảm giá'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => tester.tap(find.text('Xác nhận')));
      await waitFor(() => discount.uncertain && !discount.sending);
      expect(transport.drop, isNull);
      expect(
        identical(operations.sessionDiscount(session, branch), discount),
        isTrue,
      );
      await tester.ensureVisible(find.text('Xác minh yêu cầu cũ'));
      await tester.runAsync(() => tester.tap(find.text('Xác minh yêu cầu cũ')));
      await waitFor(
        () => !discount.uncertain && !discount.sending && discount.view != null,
      );
      expect(discount.view!.revision, 1);
      expect(discount.view!.discount, 7000);
      expect(discount.view!.total, 63000);

      await tester.pumpWidget(const SizedBox.shrink());
      final cancel = operations.orderCancellation(order, session, branch);
      String? readFailure;
      await tester.runAsync(() async {
        try {
          await cancel.refresh();
        } on MainBackendException catch (error) {
          readFailure = 'HTTP ${error.statusCode}, code ${error.errorCode}';
        } catch (error) {
          readFailure = error.runtimeType.toString();
        }
      });
      expect(
        readFailure,
        isNull,
        reason: 'Cancellation GET must match the live contract.',
      );
      expect(cancel.view!.canRequest, isTrue, reason: cancel.view!.reasonCode);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainOrderCancellationScreen(repository: cancel),
        ),
      );
      await waitFor(() => find.byType(TextField).evaluate().isNotEmpty);
      expect(cancel.view!.canRequest, isTrue);
      await tester.enterText(
        find.byType(TextField),
        'Khách đổi ý trước khi Bar nhận',
      );
      await tester.pump();
      transport.drop = ('POST', '/api/v1/orders/$order/cancellation');
      await tester.ensureVisible(find.text('Yêu cầu hủy đơn'));
      await tester.tap(find.text('Yêu cầu hủy đơn'));
      await tester.pumpAndSettle();
      await tester.runAsync(() => tester.tap(find.text('Yêu cầu hủy')));
      await waitFor(() => cancel.uncertain && !cancel.sending);
      expect(transport.drop, isNull);
      expect(
        identical(operations.orderCancellation(order, session, branch), cancel),
        isTrue,
      );
      await tester.ensureVisible(find.text('Kiểm tra / tiếp tục yêu cầu cũ'));
      await tester.runAsync(
        () => tester.tap(find.text('Kiểm tra / tiếp tục yêu cầu cũ')),
      );
      await waitFor(
        () => !cancel.uncertain && !cancel.sending && cancel.view != null,
      );
      expect(cancel.view!.operation!.state, 'COMPLETED');
      expect(find.text('Đã hủy đơn và phiếu Bar'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
    // Run Backend session-billing-stack.mjs --crud for this isolated live test.
    skip: env['AICOS_CRUD_STACK_URL'] == null,
  );
}
