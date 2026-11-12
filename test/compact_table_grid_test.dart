import 'package:aicos_mobile/models/main_operations.dart';
import 'package:aicos_mobile/models/table_model.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/tables/compact_table_grid.dart';
import 'package:aicos_mobile/widgets/tables/main_table_map_view.dart';
import 'package:aicos_mobile/widgets/tables/table_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures/main_operations_fixtures.dart' show diningTable;

void main() {
  testWidgets(
    'compact cards fit Android widths and enlarged text with badges',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      for (final width in [320.0, 360.0, 393.0, 430.0]) {
        for (final scale in [1.0, 1.6, 2.0]) {
          tester.view.physicalSize = Size(width, 900);
          await tester.pumpWidget(
            MaterialApp(
              theme: AppTheme.light,
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 900),
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: CompactTableGrid(
                      hasOperationalBadges: true,
                      itemCount: 10,
                      itemBuilder: (_, index) => TableCard(
                        compact: true,
                        table: TableModel(
                          code: 'S${(index + 1).toString().padLeft(2, '0')}',
                          area: TableArea.groundFloor,
                          areaName: 'Phòng máy lạnh',
                          status: TableStatus.values[index % 3],
                          seatCount: 4,
                          guestCount: 3,
                          startedAt: DateTime.now().subtract(
                            const Duration(minutes: 45),
                          ),
                          description: 'Phòng máy lạnh',
                        ),
                        operationalStatus:
                            TableOperationalStatus.values[index % 6],
                        onAction: () {},
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final size = tester.getSize(find.byType(TableCard).first);
          if (scale == 1 && width >= 360) {
            expect(size.width, lessThan(130));
            expect(size.height, 148);
          }
          expect(
            tester.takeException(),
            isNull,
            reason: '$width px, scale $scale',
          );
        }
      }
    },
  );

  testWidgets(
    'compact actions work and out-of-service action remains disabled',
    (tester) async {
      var calls = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: CompactTableGrid(
              itemCount: 2,
              itemBuilder: (_, index) => TableCard(
                compact: true,
                table: MainDiningTable.fromJson(diningTable()).presentation(),
                actionLabel: index == 0 ? 'Chi tiết' : 'Không nhận đơn',
                statusLabel: index == 0 ? 'Trống' : 'Ngừng phục vụ',
                actionEnabled: index == 0,
                onAction: () => calls++,
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Chi tiết'));
      await tester.pump();
      expect(calls, 1);
      final disabled = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Không nhận đơn'),
      );
      expect(disabled.onPressed, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('zero-width table grid never computes negative dimensions', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 0,
            child: CompactTableGrid(
              itemCount: 10,
              itemBuilder: (_, _) => const SizedBox(),
            ),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'dynamic branch area with ten tables keeps search and table actions',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 900);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      MainDiningTable? opened;
      final area = MainTableArea.fromJson({
        'id': 'room',
        'name': 'Phòng máy lạnh',
        'tables': [
          for (var i = 1; i <= 10; i++)
            {
              ...diningTable(id: 'table-$i'),
              'tableCode': 'L${i.toString().padLeft(2, '0')}',
              'areaId': 'room',
              'areaName': 'Phòng máy lạnh',
            },
        ],
      });
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: MainTableMapView(
              areas: [area],
              sessions: const [],
              branchName: 'Phan Xích Long',
              onTable: (table) => opened = table,
              onTakeaway: () {},
              onCreateTakeaway: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('PHÒNG MÁY LẠNH'), findsOneWidget);
      expect(find.text('10 bàn'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'L10');
      await tester.pumpAndSettle();
      expect(find.text('L01'), findsNothing);
      expect(
        find.descendant(of: find.byType(TableCard), matching: find.text('L10')),
        findsOneWidget,
      );
      expect(find.byType(TableCard), findsOneWidget);
      final size = tester.getSize(find.byType(TableCard));
      expect(size.height, 128);
      expect(size.width, lessThan(110));
      await tester.ensureVisible(find.text('+ Tạo đơn'));
      await tester.tap(find.text('+ Tạo đơn'));
      await tester.pumpAndSettle();
      expect(opened?.id, 'table-10');
      expect(tester.takeException(), isNull);
    },
  );
}
