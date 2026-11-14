import 'dart:convert';

import 'package:aicos_mobile/controllers/main_staff_controller.dart';
import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/repositories/main_identity_repository.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/screens/main_staff_screen.dart';
import 'package:aicos_mobile/services/main_backend_client.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/tables/main_table_map_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';

import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show authResponse, userJson;

void main() {
  testWidgets(
    'home shows the signed-in cashier name returned by me at Android widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            final path = request.url.path;
            if (path.endsWith('/login')) return authResponse();
            if (path.endsWith('/me')) {
              return jsonResponse({
                ...userJson(),
                'fullName': 'Nguyễn Thùy Linh',
              });
            }
            if (path.endsWith('/branches/branch-id')) {
              return jsonResponse({
                'id': 'branch-id',
                'name': 'Hồ Con Rùa (Q.3)',
              });
            }
            if (path.endsWith('/floor-plan')) return jsonResponse(floorPlan());
            if (path.endsWith('/sessions')) return jsonResponse([]);
            throw StateError('Unexpected endpoint $path');
          }),
        ),
      );
      await identity.login('linh.cashier@example.test', 'test-only-password');
      final controller = MainStaffController(
        MainOperationsRepository(identity),
      );
      addTearDown(controller.dispose);
      for (final width in [360.0, 393.0, 430.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: MainStaffScreen(controller: controller),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Nguyễn Thùy Linh'), findsOneWidget);
        expect(find.text('AICOS'), findsOneWidget);
        expect(find.text('Chào bạn, Thu ngân'), findsOneWidget);
        expect(
          find.textContaining('Chi nhánh: Hồ Con Rùa (Q.3)'),
          findsOneWidget,
        );
        expect(find.textContaining('Thu ngân thử nghiệm'), findsNothing);
        expect(tester.takeException(), isNull, reason: '$width');
      }
      await tester.tap(
        find.byWidgetPredicate(
          (widget) => widget is IconButton && widget.tooltip == 'Cá nhân',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nguyễn Thùy Linh'), findsOneWidget);
      expect(find.text('Thu ngân'), findsWidgets);
    },
  );

  testWidgets(
    'main table map keeps cards, dynamic areas and takeaway at Android widths',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [360.0, 393.0, 430.0]) {
        tester.view.physicalSize = Size(width, 900);
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: MainTableMapView(
                areas: jsonObjects(
                  floorPlan()['areas'],
                ).map(MainTableArea.fromJson).toList(),
                sessions: const [],
                branchName: 'Chi nhánh thử nghiệm',
                onTable: (_) {},
                onTakeaway: () {},
                onCreateTakeaway: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Sân vườn phía Đông'), findsWidgets);
        expect(find.text('Mang về'), findsOneWidget);
        expect(find.text('MANG VỀ'), findsNothing);
        expect(find.text('NGỪNG PHỤC VỤ'), findsOneWidget);
        expect(find.text('Dọn xong'), findsNothing);
        expect(tester.takeException(), isNull, reason: '$width');
      }
    },
  );

  testWidgets(
    'main uses existing Table Detail and Create Order widgets with real-shaped DTOs',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final posts = <Map<String, dynamic>>[];
      final identity = MainIdentityRepository(
        MainBackendClient(
          baseUrl: Uri.parse('https://gateway.example.test'),
          client: MockClient((request) async {
            final path = request.url.path;
            if (path.endsWith('/login')) return authResponse();
            if (path.endsWith('/me')) return jsonResponse(userJson());
            if (path.endsWith('/branches/branch-id')) {
              return jsonResponse({
                'id': 'branch-id',
                'name': 'Chi nhánh thử nghiệm',
              });
            }
            if (path.endsWith('/floor-plan')) {
              return jsonResponse({
                ...floorPlan(),
                'areas': [
                  {
                    'id': 'area-1',
                    'name': 'Sân vườn phía Đông',
                    'tables': [diningTable(status: 'Occupied')],
                  },
                ],
              });
            }
            if (path.endsWith('/dining-tables/table-1')) {
              return jsonResponse(diningTable(status: 'Occupied'));
            }
            if (path.endsWith('/sessions')) {
              return jsonResponse([
                {
                  'id': 'session-1',
                  'tableId': 'table-1',
                  'tableCode': 'S01',
                  'openedAtUtc': '2026-11-13T07:00:00Z',
                  'due': 0,
                },
              ]);
            }
            if (path.endsWith('/bill')) {
              return jsonResponse({
                'sessionId': 'session-1',
                'total': 0,
                'paid': 0,
                'due': 0,
                'orders': [],
              });
            }
            if (path.endsWith('/menu')) return jsonResponse(menu());
            if (path.endsWith('/capabilities')) {
              return jsonResponse(counterCapabilities);
            }
            if (path == '/api/v1/orders/' && request.method == 'POST') {
              posts.add(jsonDecode(request.body) as Map<String, dynamic>);
              expect(request.headers['Idempotency-Key'], isNotEmpty);
              return jsonResponse(mainOrder(), 201);
            }
            throw StateError('Unexpected endpoint $path');
          }),
        ),
      );
      await identity.login('cashier', 'secret');
      final controller = MainStaffController(
        MainOperationsRepository(identity),
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: MainStaffScreen(controller: controller, initialIndex: 1),
        ),
      );
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Chi tiết').first);
      await tester.tap(find.text('Chi tiết').first);
      await tester.pumpAndSettle();
      expect(find.text('Chi tiết bàn S01'), findsOneWidget);
      expect(find.text('Các lượt gọi món'), findsOneWidget);
      expect(find.textContaining('Chi nhánh Q.1'), findsNothing);
      await tester.tap(find.text('Gọi thêm món'));
      await tester.pumpAndSettle();
      expect(find.text('Món đặc biệt'), findsOneWidget);
      expect(find.text('Cà phê thử nghiệm'), findsOneWidget);
      await tester.tap(find.byTooltip('Chọn Cà phê thử nghiệm'));
      await tester.pumpAndSettle();
      expect(find.text('Chọn Kích Cỡ (Size)'), findsOneWidget);
      expect(find.text('100% (Tiêu chuẩn)'), findsNothing);
      await tester.tap(find.text('Size Lớn'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm món'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm kem (+3.000đ)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Thêm vào giỏ'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xem giỏ hàng'));
      await tester.pumpAndSettle();
      expect(find.text('Lớn · Thêm kem'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(posts, isEmpty); // Adding to cart must not submit or pay an order.
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
