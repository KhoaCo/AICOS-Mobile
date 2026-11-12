import 'package:aicos_mobile/models/takeaway_map_entry.dart';
import 'package:aicos_mobile/models/takeaway_slots.dart';
import 'package:aicos_mobile/theme/app_theme.dart';
import 'package:aicos_mobile/widgets/tables/takeaway_empty_slot.dart';
import 'package:aicos_mobile/widgets/tables/takeaway_map_section.dart';
import 'package:aicos_mobile/widgets/tables/takeaway_map_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

TakeawayMapEntry entry(String id) => TakeawayMapEntry(
  id: id,
  code: 'ORDER-$id',
  status: 'Chờ Bar',
  amount: 35000,
  time: '14:15',
);

Widget preview({
  List<TakeawayMapEntry> orders = const [],
  Future<String?> Function()? create,
  ValueChanged<String>? onOrder,
}) => MaterialApp(
  theme: AppTheme.light,
  home: Scaffold(
    body: SingleChildScrollView(
      child: TakeawayMapSection(
        orders: orders,
        onCreate: () {},
        onOrder: onOrder ?? (_) {},
        onCreateOrder: create,
      ),
    ),
  ),
);

void main() {
  test('ten positions preserve existing IDs and never hide overflow', () {
    final slots = TakeawaySlots();
    slots.synchronize([for (var i = 1; i <= 11; i++) 'order-$i']);
    expect(slots.position('order-1'), 1);
    expect(slots.position('order-10'), 10);
    expect(slots.position('order-11'), isNull);
    slots.synchronize(['order-2', 'new']);
    expect(slots.position('order-2'), 2);
    expect(slots.position('new'), 1);
    slots.placeCreated('new', 7);
    slots.synchronize(['order-2', 'new']);
    expect(slots.position('new'), 7);
    expect(() => slots.placeCreated('invalid', 11), throwsRangeError);
  });

  testWidgets('empty takeaway area has exactly MV01 through MV10', (
    tester,
  ) async {
    await tester.pumpWidget(preview());
    await tester.pumpAndSettle();
    expect(find.byType(TakeawayEmptySlot), findsNWidgets(10));
    expect(find.byType(TakeawayMapTile), findsNothing);
    expect(find.text('MV01'), findsOneWidget);
    expect(find.text('MV10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('cancelled creation leaves the selected position empty', (
    tester,
  ) async {
    var creates = 0;
    await tester.pumpWidget(
      preview(
        create: () async {
          creates++;
          return null;
        },
      ),
    );
    await tester.tap(find.byKey(const ValueKey('takeaway-empty-3')));
    await tester.pumpAndSettle();
    expect(creates, 1);
    expect(find.byType(TakeawayEmptySlot), findsNWidgets(10));
    expect(find.byType(TakeawayMapTile), findsNothing);
  });

  testWidgets('only a returned real order occupies the chosen position', (
    tester,
  ) async {
    final orders = ValueNotifier<List<TakeawayMapEntry>>([]);
    addTearDown(orders.dispose);
    String? opened;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ValueListenableBuilder<List<TakeawayMapEntry>>(
              valueListenable: orders,
              builder: (_, value, _) => TakeawayMapSection(
                orders: value,
                onCreate: () {},
                onOrder: (id) => opened = id,
                onCreateOrder: () async {
                  orders.value = [entry('real')];
                  return 'real';
                },
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('takeaway-empty-3')));
    await tester.pumpAndSettle();
    final tile = find.byKey(const ValueKey('takeaway-order-real'));
    expect(
      find.descendant(of: tile, matching: find.text('MV03')),
      findsOneWidget,
    );
    expect(find.byType(TakeawayEmptySlot), findsNWidgets(9));
    await tester.tap(tile);
    expect(opened, 'real');
    expect(tester.takeException(), isNull);
  });

  testWidgets('failure does not fabricate an occupied slot', (tester) async {
    await tester.pumpWidget(
      preview(create: () async => throw StateError('test failure')),
    );
    await tester.tap(find.byKey(const ValueKey('takeaway-empty-1')));
    await tester.pumpAndSettle();
    expect(find.byType(TakeawayEmptySlot), findsNWidgets(10));
    expect(find.byType(TakeawayMapTile), findsNothing);
    expect(
      find.text('Chưa tạo được đơn. Ô mang về vẫn trống.'),
      findsOneWidget,
    );
  });

  testWidgets('orders beyond ten slots remain reachable by real ID', (
    tester,
  ) async {
    String? opened;
    await tester.pumpWidget(
      preview(
        orders: [for (var i = 1; i <= 11; i++) entry('$i')],
        onOrder: (id) => opened = id,
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(TakeawayMapTile), findsNWidgets(11));
    expect(find.byType(TakeawayEmptySlot), findsNothing);
    expect(find.text('MV11'), findsNothing);
    final extra = find.byKey(const ValueKey('takeaway-order-11'));
    await tester.ensureVisible(extra);
    await tester.tap(extra);
    expect(opened, '11');
  });
}
