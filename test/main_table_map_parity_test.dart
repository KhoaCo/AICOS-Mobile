import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/main_takeaway_summary.dart';
import 'package:aicos_mobile/repositories/main_operations_repository.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/tables/main_table_map_view.dart';
import 'package:aicos_mobile/widgets/tables/table_area_section.dart';
import 'package:aicos_mobile/widgets/tables/table_empty_state.dart';
import 'package:aicos_mobile/widgets/tables/takeaway_sections.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'fixtures/main_operations_fixtures.dart';
import 'main_identity_repository_test.dart' show repository, authResponse;

MainTableArea area(String id, String name) => MainTableArea.fromJson({
  'id': id,
  'name': name,
  'tables': [
    {
      ...diningTable(id: 'table-$id'),
      'tableCode': id == 'a' ? 'S01' : 'L01',
      'areaId': id,
      'areaName': name,
    },
  ],
});

Widget preview({
  String branch = 'b1',
  List<MainTableArea>? areas,
  List<MainTableSession> sessions = const [],
  double textScale = 1,
}) => MaterialApp(
  theme: AppTheme.light,
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(
      context,
    ).copyWith(textScaler: TextScaler.linear(textScale)),
    child: child!,
  ),
  home: Scaffold(
    body: MainTableMapView(
      branchId: branch,
      branchName: branch,
      areas: areas ?? [area('a', 'Tầng trệt'), area('b', 'Phòng riêng')],
      sessions: sessions,
      onTable: (_) {},
      onTakeaway: () {},
      onCreateTakeaway: () {},
    ),
  ),
);

void main() {
  testWidgets('enlarged text retains shared map without overflow', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(preview(textScale: 1.4));
    await tester.pumpAndSettle();
    expect(find.byType(TakeawayAreaSection), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  test(
    'summary uses a whole-branch GET and old runtime remains unknown',
    () async {
      var supported = true;
      final identity = repository(
        MockClient((request) async {
          if (request.url.path.endsWith('/login')) return authResponse();
          expect(request.method, 'GET');
          expect(request.url.path, '/api/v1/orders/staff/takeaway-summary');
          expect(request.url.queryParameters['branchId'], 'branch-id');
          return supported
              ? jsonResponse({
                  'branchId': 'branch-id',
                  'activeOrders': 35,
                  'readyOrders': 7,
                })
              : jsonResponse({}, 404);
        }),
      );
      await identity.login('cashier', 'secret');
      final source = MainOperationsRepository(identity);
      expect((await source.takeawaySummary('branch-id'))!.activeOrders, 35);
      supported = false;
      expect(await source.takeawaySummary('branch-id'), isNull);
    },
  );

  test('summary rejects branch mismatch and impossible counts', () async {
    final identity = repository(
      MockClient(
        (request) async => request.url.path.endsWith('/login')
            ? authResponse()
            : jsonResponse({
                'branchId': 'wrong',
                'activeOrders': 1,
                'readyOrders': 1,
              }),
      ),
    );
    await identity.login('cashier', 'secret');
    await expectLater(
      MainOperationsRepository(identity).takeawaySummary('branch-id'),
      throwsFormatException,
    );
    expect(
      () => MainTakeawaySummary.fromJson({
        'branchId': 'b',
        'activeOrders': 1,
        'readyOrders': 2,
      }),
      throwsFormatException,
    );
    expect(
      MainTakeawaySummary.fromJson({
        'branchId': 'b',
        'activeOrders': 2,
        'readyOrders': 0,
        'readyOrdersKnown': false,
      }).readyOrdersKnown,
      isFalse,
    );
  });

  for (final width in [360.0, 393.0, 430.0]) {
    testWidgets(
      'shared sections, filter combinations and empty state at $width',
      (tester) async {
        tester.view.physicalSize = Size(width, 900);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final session = MainTableSession.fromJson({
          'id': 's',
          'tableId': 'table-a',
          'tableCode': 'S01',
          'openedAtUtc': '2026-11-13T07:00:00Z',
          'due': 0,
        });
        await tester.pumpWidget(preview(sessions: [session]));
        await tester.pumpAndSettle();
        expect(find.byType(TakeawayAreaSection), findsOneWidget);
        expect(find.byType(TableAreaSection), findsWidgets);
        expect(find.text('Có khách (1)'), findsOneWidget);
        await tester.ensureVisible(find.text('Có khách (1)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Có khách (1)'));
        await tester.pumpAndSettle();
        expect(find.byType(TakeawayAreaSection), findsNothing);
        expect(find.text('S01'), findsOneWidget);
        expect(find.text('L01'), findsNothing);
        await tester.enterText(find.byType(TextField), 'L01');
        await tester.pumpAndSettle();
        expect(find.byType(TableEmptyState), findsOneWidget);
        await tester.tap(find.byTooltip('Xóa tìm kiếm'));
        await tester.pumpAndSettle();
        expect(find.text('S01'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('branch change resets old search and area filter', (
    tester,
  ) async {
    await tester.pumpWidget(preview());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tầng trệt (1)'));
    await tester.enterText(find.byType(TextField), 'S01');
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      preview(branch: 'b2', areas: [area('b', 'Phòng riêng')]),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(find.text('L01'), findsOneWidget);
    expect(find.byType(TableEmptyState), findsNothing);
  });
}
